extends SceneTree

## 通用參數化美術後處理工具（支援背景裁切、BFS 去背、攻擊刀光去背與寶箱異色變體）
## 用法：透過 .agents/skills/asset-pipeline/scripts/run_asset_pipeline.ps1 呼叫

func _init() -> void:
	var opts := _parse_user_args()
	var mode: String = opts.get("mode", "")
	var input_path: String = opts.get("input", "")
	var output_res: String = opts.get("output", "")
	var size: int = int(opts.get("size", "256"))
	var protect_uv := _parse_rect2(opts.get("protect-uv", ""))
	var skip_inner_holes: bool = opts.has("skip-inner-holes")

	if mode == "" or input_path == "":
		push_error("[AssetPipeline] Missing required --mode or --input argument.")
		quit(1)
		return

	match mode:
		"bg":
			if output_res == "":
				push_error("[AssetPipeline] --output is required for bg mode.")
				quit(1)
				return
			_ensure_parent_dir(output_res)
			_process_background(input_path, output_res)
		"sprite":
			if output_res == "":
				push_error("[AssetPipeline] --output is required for sprite mode.")
				quit(1)
				return
			_ensure_parent_dir(output_res)
			_process_cutout_sprite(input_path, output_res, size, size, protect_uv, skip_inner_holes)
		"attack":
			if output_res == "":
				push_error("[AssetPipeline] --output is required for attack mode.")
				quit(1)
				return
			_ensure_parent_dir(output_res)
			_process_attack_sprite(input_path, output_res, size, size, protect_uv)
		"chest_variants":
			_generate_closed_chest_variants(input_path)
		_:
			push_error("[AssetPipeline] Unknown mode: " + mode)
			quit(1)
			return

	quit(0)

func _parse_user_args() -> Dictionary:
	var out: Dictionary = {}
	for raw in OS.get_cmdline_user_args():
		if raw.begins_with("--"):
			var trimmed := raw.substr(2)
			var eq_idx := trimmed.find("=")
			if eq_idx == -1:
				out[trimmed] = "true"
			else:
				out[trimmed.substr(0, eq_idx)] = trimmed.substr(eq_idx + 1)
	return out

func _parse_rect2(raw: String) -> Rect2:
	if raw == "":
		return Rect2()
	var parts := raw.split(",")
	if parts.size() != 4:
		return Rect2()
	return Rect2(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))

func _ensure_parent_dir(res_path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(res_path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())

func _process_background(src_abs: String, dst_res: String) -> void:
	var img := Image.load_from_file(src_abs)
	if img == null or img.is_empty():
		push_error("[AssetPipeline] Failed to load background: " + src_abs)
		quit(1)
		return
	var w := img.get_width()
	var h := img.get_height()
	var target_h := int(float(w) * 310.0 / 720.0)
	if target_h < h:
		var crop_y := int((h - target_h) * 0.65)
		img = img.get_region(Rect2i(0, crop_y, w, target_h))
	img.resize(720, 310, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(dst_res))
	print("[AssetPipeline][BG] Saved: ", dst_res)

func _is_bg_white(c: Color) -> bool:
	var lum := (c.r + c.g + c.b) / 3.0
	var max_c := maxf(c.r, maxf(c.g, c.b))
	var min_c := minf(c.r, minf(c.g, c.b))
	return lum > 0.87 and (max_c - min_c) < 0.14

func _process_cutout_sprite(src_abs: String, dst_res: String, out_w: int, out_h: int, protect_uv: Rect2, skip_inner_holes: bool) -> void:
	var img := Image.load_from_file(src_abs)
	if img == null or img.is_empty():
		push_error("[AssetPipeline] Failed to load sprite: " + src_abs)
		quit(1)
		return

	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8)

	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)

	var queue: Array[Vector2i] = []
	for x in range(w):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in range(h):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))

	var px_rect := Rect2(protect_uv.position.x * w, protect_uv.position.y * h, protect_uv.size.x * w, protect_uv.size.y * h)
	if not skip_inner_holes:
		for y in range(h):
			for x in range(w):
				if px_rect.size != Vector2.ZERO and px_rect.has_point(Vector2(x, y)):
					continue
				var c := img.get_pixel(x, y)
				if c.r > 0.96 and c.g > 0.96 and c.b > 0.96:
					queue.append(Vector2i(x, y))

	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			continue
		if px_rect.size != Vector2.ZERO and px_rect.has_point(Vector2(p.x, p.y)):
			continue
		var idx := p.y * w + p.x
		if visited[idx] == 1:
			continue
		visited[idx] = 1

		var col := img.get_pixel(p.x, p.y)
		if _is_bg_white(col):
			img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
			queue.append(Vector2i(p.x + 1, p.y))
			queue.append(Vector2i(p.x - 1, p.y))
			queue.append(Vector2i(p.x, p.y + 1))
			queue.append(Vector2i(p.x, p.y - 1))

	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				var has_trans_neighbor := (
					img.get_pixel(x + 1, y).a == 0.0 or
					img.get_pixel(x - 1, y).a == 0.0 or
					img.get_pixel(x, y + 1).a == 0.0 or
					img.get_pixel(x, y - 1).a == 0.0
				)
				if has_trans_neighbor:
					var lum := (c.r + c.g + c.b) / 3.0
					if lum > 0.72:
						c.a = clampf((0.92 - lum) / 0.20, 0.0, 0.75)
						c.r *= 0.65
						c.g *= 0.65
						c.b *= 0.65
						img.set_pixel(x, y, c)

	_crop_center_and_save(img, dst_res, out_w, out_h, 0.05)
	print("[AssetPipeline][Sprite] Saved: ", dst_res)

func _is_attack_bg_candidate(c: Color) -> bool:
	var max_c := maxf(c.r, maxf(c.g, c.b))
	var min_c := minf(c.r, minf(c.g, c.b))
	var lum := (c.r + c.g + c.b) / 3.0
	if lum > 0.86 and (max_c - min_c) < 0.16:
		return true
	return min_c > 0.82 and lum > 0.89

func _has_nearby_dark_outline(img: Image, x: int, y: int, w: int, h: int) -> bool:
	for dy in range(-3, 4):
		var ny := y + dy
		if ny < 0 or ny >= h:
			continue
		for dx in range(-3, 4):
			var nx := x + dx
			if nx < 0 or nx >= w:
				continue
			var nc := img.get_pixel(nx, ny)
			if nc.r < 0.22 and nc.g < 0.22 and nc.b < 0.22:
				return true
	return false

func _process_attack_sprite(src_abs: String, dst_res: String, out_w: int, out_h: int, protect_uv: Rect2) -> void:
	var img := Image.load_from_file(src_abs)
	if img == null or img.is_empty():
		push_error("[AssetPipeline] Failed to load attack sprite: " + src_abs)
		quit(1)
		return

	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8)

	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)

	var queue: Array[Vector2i] = []
	for x in range(w):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in range(h):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))

	var px_rect := Rect2(protect_uv.position.x * w, protect_uv.position.y * h, protect_uv.size.x * w, protect_uv.size.y * h)
	for y in range(4, h - 4, 2):
		for x in range(4, w - 4, 2):
			if px_rect.size != Vector2.ZERO and px_rect.has_point(Vector2(x, y)):
				continue
			var c := img.get_pixel(x, y)
			if c.r > 0.95 and c.g > 0.95 and c.b > 0.95:
				if _has_nearby_dark_outline(img, x, y, w, h):
					queue.append(Vector2i(x, y))

	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			continue
		if px_rect.size != Vector2.ZERO and px_rect.has_point(Vector2(p.x, p.y)):
			continue
		var idx := p.y * w + p.x
		if visited[idx] == 1:
			continue
		visited[idx] = 1

		var col := img.get_pixel(p.x, p.y)
		if _is_attack_bg_candidate(col):
			img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
			queue.append(Vector2i(p.x + 1, p.y))
			queue.append(Vector2i(p.x - 1, p.y))
			queue.append(Vector2i(p.x, p.y + 1))
			queue.append(Vector2i(p.x, p.y - 1))

	for _pass_idx in range(3):
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var c := img.get_pixel(x, y)
				if c.a <= 0.01:
					continue
				var has_trans_neighbor := (
					img.get_pixel(x + 1, y).a < 0.25 or
					img.get_pixel(x - 1, y).a < 0.25 or
					img.get_pixel(x, y + 1).a < 0.25 or
					img.get_pixel(x, y - 1).a < 0.25
				)
				if has_trans_neighbor:
					var min_c := minf(c.r, minf(c.g, c.b))
					var max_c := maxf(c.r, maxf(c.g, c.b))
					var sat := (max_c - min_c) / maxf(0.001, max_c)
					if min_c > 0.60:
						if sat > 0.18:
							var alpha := clampf(1.0 - min_c * 0.85, 0.15, 0.92)
							var nr := clampf((c.r - min_c * 0.75) / alpha, 0.0, 1.0)
							var ng := clampf((c.g - min_c * 0.75) / alpha, 0.0, 1.0)
							var nb := clampf((c.b - min_c * 0.75) / alpha, 0.0, 1.0)
							img.set_pixel(x, y, Color(nr, ng, nb, alpha))
						else:
							var alpha := clampf((0.86 - min_c) / 0.26, 0.0, 0.70)
							img.set_pixel(x, y, Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, alpha))

	_crop_center_and_save(img, dst_res, out_w, out_h, 0.08)
	print("[AssetPipeline][Attack] Saved: ", dst_res)

func _crop_center_and_save(img: Image, dst_res: String, out_w: int, out_h: int, alpha_threshold: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var min_x := w
	var min_y := h
	var max_x := 0
	var max_y := 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > alpha_threshold:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)

	if max_x > min_x and max_y > min_y:
		var pad := 8
		min_x = maxi(0, min_x - pad)
		min_y = maxi(0, min_y - pad)
		max_x = mini(w - 1, max_x + pad)
		max_y = mini(h - 1, max_y + pad)
		var bw := max_x - min_x + 1
		var bh := max_y - min_y + 1
		var cropped := img.get_region(Rect2i(min_x, min_y, bw, bh))
		var side := maxi(bw, bh)
		var square := Image.create(side, side, false, Image.FORMAT_RGBA8)
		square.fill(Color(0, 0, 0, 0))
		square.blit_rect(cropped, Rect2i(0, 0, bw, bh), Vector2i(int((side - bw) * 0.5), int((side - bh) * 0.5)))
		square.resize(out_w, out_h, Image.INTERPOLATE_LANCZOS)
		square.save_png(ProjectSettings.globalize_path(dst_res))
	else:
		img.resize(out_w, out_h, Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path(dst_res))

func _generate_closed_chest_variants(base_closed_path: String) -> void:
	var resolved := ProjectSettings.globalize_path(base_closed_path) if base_closed_path.begins_with("res://") else base_closed_path
	var base_img := Image.load_from_file(resolved)
	if base_img == null or base_img.is_empty():
		push_error("[AssetPipeline] Failed to load base closed chest: " + resolved)
		quit(1)
		return

	var w := base_img.get_width()
	var h := base_img.get_height()
	var lux_img := base_img.duplicate() as Image
	var ult_img := base_img.duplicate() as Image
	ult_img.resize(280, 280, Image.INTERPOLATE_LANCZOS)

	for y in range(h):
		for x in range(w):
			var c := lux_img.get_pixel(x, y)
			if c.a > 0.01 and c.h >= 0.48 and c.h <= 0.74 and c.s > 0.20:
				var new_h := fmod(0.85 + (c.h - 0.50) * 0.45, 1.0)
				lux_img.set_pixel(x, y, Color.from_hsv(new_h, minf(1.0, c.s * 1.1), c.v, c.a))

	var uw := ult_img.get_width()
	var uh := ult_img.get_height()
	for y in range(uh):
		for x in range(uw):
			var c := ult_img.get_pixel(x, y)
			if c.a > 0.01 and c.h >= 0.48 and c.h <= 0.74 and c.s > 0.20:
				var rainbow_h := fmod(float(x + y) / float(uw + uh) * 1.8, 1.0)
				var new_v := clampf(c.v * 1.55 + 0.18, 0.0, 1.0)
				var new_s := clampf(c.s * 0.38, 0.12, 0.45)
				ult_img.set_pixel(x, y, Color.from_hsv(rainbow_h, new_s, new_v, c.a))

	lux_img.save_png(ProjectSettings.globalize_path("res://assets/sprites/chest_luxury_closed.png"))
	ult_img.save_png(ProjectSettings.globalize_path("res://assets/sprites/chest_ultimate_closed.png"))
	print("[AssetPipeline][ChestVariants] Saved chest_luxury_closed.png & chest_ultimate_closed.png")
