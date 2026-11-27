class_name DroppedItemFX
extends Control

var item: EquipmentData
var glow_color: Color = Color.WHITE
var aura_pulse: float = 0.0
var icon_slot: IconSlot

func _init(p_item: EquipmentData) -> void:
	item = p_item
	glow_color = item.get_rarity_color()
	custom_minimum_size = Vector2(56, 56)
	size = Vector2(56, 56)
	pivot_offset = Vector2(28, 28)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	icon_slot = IconSlot.new(Vector2(56, 56))
	icon_slot.setup_equipment(item, item.slot)
	icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon_slot)

func play_parabolic_drop(
	origin_pos: Vector2,
	land_pos: Vector2,
	apex_y: float,
	bag_target_pos: Vector2,
	ground_wait: float,
	start_delay: float = 0.0,
	ignore_pause: bool = false,
	on_landed: Callable = Callable(),
	on_arrived_bag: Callable = Callable()
) -> void:
	position = origin_pos - Vector2(28, 28)
	scale = Vector2(0.38, 0.38)
	modulate.a = 0.0
	if ignore_pause:
		process_mode = Node.PROCESS_MODE_ALWAYS

	var tw := create_tween()
	if ignore_pause:
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if start_delay > 0.0:
		tw.tween_interval(start_delay)

	# 1. 拋物線噴出並彈跳落地
	tw.tween_property(self, "modulate:a", 1.0, 0.11)
	tw.parallel().tween_property(self, "scale", Vector2(1.20, 1.20), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "position:x", land_pos.x, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "position:y", apex_y, 0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(self, "position:y", land_pos.y, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "scale", Vector2(1.02, 1.02), 0.24)

	# 2. 觸地瞬間回呼 (彈出裝備名稱文字) + 停留閃耀展示
	if on_landed.is_valid():
		tw.chain().tween_callback(on_landed)
	tw.chain().tween_interval(ground_wait)

	# 3. 飛向背包區域收納
	tw.chain().tween_property(self, "position", bag_target_pos, 0.37).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "scale", Vector2(0.35, 0.35), 0.37).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(self, "modulate:a", 0.25, 0.37)

	# 4. 到達背包回呼並釋放特效節點
	tw.chain().tween_callback(func():
		if on_arrived_bag.is_valid():
			on_arrived_bag.call()
		queue_free()
	)

func _process(delta: float) -> void:
	aura_pulse += delta * 5.0
	queue_redraw()

func _draw() -> void:
	var r := item.rarity
	var pulse := (sin(aura_pulse) + 1.0) * 0.5 # 0.0 ~ 1.0
	var center := size * 0.5
	
	# 根據品階強度決定光芒大小與層數
	var base_radius := 30.0 + r * 5.0 + pulse * (4.0 + r * 2.5)
	
	# 外層光暈
	var outer_alpha := clampf(0.12 + r * 0.06 + pulse * 0.08, 0.1, 0.7)
	draw_circle(center, base_radius * 1.3, Color(glow_color.r, glow_color.g, glow_color.b, outer_alpha * 0.45))
	
	# 中層聚光
	var mid_alpha := clampf(0.20 + r * 0.08, 0.15, 0.8)
	draw_circle(center, base_radius, Color(glow_color.r, glow_color.g, glow_color.b, mid_alpha))
	
	# 高階裝備 (紫、橘、彩虹) 額外繪製放射光芒星芒
	if r >= 4:
		var rays := 4 if r == 4 else (6 if r == 5 else 8)
		var ray_len := base_radius * (1.3 + (r - 4) * 0.35 + pulse * 0.3)
		var ray_color := Color.WHITE.lerp(glow_color, 0.35)
		ray_color.a = clampf(0.4 + r * 0.1 + pulse * 0.2, 0.3, 0.95)
		var rot_offset := aura_pulse * (0.8 if r < 6 else 1.5)
		for i in range(rays):
			var ang := (TAU / float(rays)) * i + rot_offset
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(center, center + dir * ray_len, ray_color, 2.5 + (r - 4) * 1.0)
			
	# 彩虹神話額外繪製旋轉閃爍彩虹環
	if r >= 6:
		var rainbow_col := Color.from_hsv(fmod(aura_pulse * 0.3, 1.0), 0.75, 1.0, 0.85)
		draw_arc(center, base_radius * 1.15, 0, TAU, 32, rainbow_col, 3.5)
