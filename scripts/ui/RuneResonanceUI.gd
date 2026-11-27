class_name RuneResonanceUI
extends Control

## 🔮 遠古符文石共鳴祭壇 (結合方案 1：三符文聽牌/開獎共鳴演出 + 方案 2：共鳴能量條累積與升溫保底)
## 全程採用程式原生幾何與魔法符文繪製 (_draw)，不帶任何轉盤/拉霸等博弈圖騰。

var anim_time: float = 0.0
var displayed_resonance: float = 0.0

# 三枚符文石狀態：
# 第 1 枚 [炎之符文]：平時殺小怪吸收魂火閃爍充能；當共鳴度 >= 40% 或菁英怪來襲時常駐點亮
# 第 2 枚 [雷之符文]：當菁英怪登場（聽牌狀態）或共鳴度 >= 80% 時點亮鎖定！
# 第 3 枚 [天罰符文]：擊敗菁英怪時觸發 0.85 秒「符文共鳴衝擊（瞇牌開獎）」演出！
var rune_flash: Array[float] = [0.0, 0.0, 0.0]

# 第三符文開獎演出狀態
var is_judging: bool = false
var judge_timer: float = 0.0
var judge_duration: float = 0.88
var judge_will_succeed: bool = false
var judge_result_hold_timer: float = 0.0
var judge_result_state: int = 0 # 0=無, 1=共鳴成功(大獎), 2=封印未破(殘響轉化能量)
var shake_offset: Vector2 = Vector2.ZERO

# 飛行魂火粒子 (怪物死亡時飛入符文石座的能量球)
var soul_orbs: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(310, 68)
	size = Vector2(310, 68)
	displayed_resonance = GameManager.rune_resonance

func _process(delta: float) -> void:
	if not visible:
		return
	anim_time += delta
	displayed_resonance = move_toward(displayed_resonance, GameManager.rune_resonance, delta * 95.0)

	for i in range(3):
		if rune_flash[i] > 0.0:
			rune_flash[i] = maxf(0.0, rune_flash[i] - delta * 2.8)

	# 更新飛行魂火粒子
	for i in range(soul_orbs.size() - 1, -1, -1):
		var orb: Dictionary = soul_orbs[i]
		orb["t"] = float(orb["t"]) + delta / maxf(0.1, float(orb["duration"]))
		if float(orb["t"]) >= 1.0:
			var target_idx: int = int(orb.get("target_rune", 0))
			if target_idx >= 0 and target_idx < 3:
				rune_flash[target_idx] = 1.0
			soul_orbs.remove_at(i)

	# 第三符文共鳴開獎演出計時
	if is_judging:
		judge_timer += delta
		var ratio := clampf(judge_timer / judge_duration, 0.0, 1.0)
		# 震動隨時間越來越劇烈
		var amp := 1.5 + ratio * 4.5
		shake_offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
		if judge_timer >= judge_duration:
			is_judging = false
			shake_offset = Vector2.ZERO
			judge_result_state = 1 if judge_will_succeed else 2
			judge_result_hold_timer = 0.55
			rune_flash[2] = 1.0
	elif judge_result_hold_timer > 0.0:
		judge_result_hold_timer = maxf(0.0, judge_result_hold_timer - delta)
		if judge_result_hold_timer <= 0.0:
			judge_result_state = 0

	queue_redraw()

## 生成從怪物位置飛向符文石座的魔力魂火 (local 座標相對於本 Control)
func spawn_soul_orb_from_global(global_from: Vector2, target_rune_idx: int, col: Color) -> void:
	var local_from := global_from - position
	var rune_centers := _get_rune_centers()
	var clamped_idx := clampi(target_rune_idx, 0, 2)
	var local_to: Vector2 = rune_centers[clamped_idx]
	var ctrl_pt := (local_from + local_to) * 0.5 + Vector2(randf_range(-35.0, 35.0), -42.0)
	soul_orbs.append({
		"from": local_from,
		"ctrl": ctrl_pt,
		"to": local_to,
		"t": 0.0,
		"duration": 0.34,
		"target_rune": clamped_idx,
		"color": col
	})

## 啟動菁英怪擊殺時的「第三符文石・共鳴覺醒判定」演出
func play_third_rune_judgment(will_succeed: bool, on_finished: Callable) -> void:
	is_judging = true
	judge_timer = 0.0
	judge_will_succeed = will_succeed
	judge_result_state = 0
	rune_flash[0] = 1.0
	rune_flash[1] = 1.0
	rune_flash[2] = 1.0

	var tw := create_tween()
	tw.tween_interval(judge_duration)
	tw.tween_callback(func():
		if on_finished.is_valid():
			on_finished.call()
	)

func _get_rune_centers() -> Array[Vector2]:
	return [
		Vector2(68, 24),
		Vector2(155, 24),
		Vector2(242, 24)
	]

func _get_temp_color(res: float) -> Color:
	if res >= 100.0:
		var p := (sin(anim_time * 8.0) + 1.0) * 0.5
		return Color(1.0, 0.85, 0.2).lerp(Color(1.0, 0.45, 0.1), p)
	elif res >= 80.0:
		return Color(1.0, 0.38, 0.22) # 暗紅熾焰臨界
	elif res >= 40.0:
		return Color(0.75, 0.42, 1.0) # 紫電魔力激盪
	else:
		return Color(0.32, 0.78, 1.0) # 幽藍奧術充能

func _draw() -> void:
	var res := displayed_resonance
	var temp_col := _get_temp_color(res)
	var is_elite_active := GameManager.is_current_enemy_elite or GameManager.next_is_elite or is_judging
	var centers := _get_rune_centers()

	# 1. 石座底板與古老邊框
	var base_rect := Rect2(shake_offset.x, shake_offset.y, size.x, size.y)
	var bg_col := Color(0.07, 0.08, 0.13, 0.90)
	if is_judging:
		bg_col = Color(0.18, 0.07, 0.12, 0.95)
	elif is_elite_active:
		bg_col = Color(0.14, 0.08, 0.16, 0.92)
	draw_rect(base_rect, bg_col)

	var border_col := temp_col
	if is_judging:
		var pulse := (sin(anim_time * 24.0) + 1.0) * 0.5
		border_col = Color(1.0, 0.85, 0.25).lerp(Color(1.0, 0.3, 0.2), pulse)
	elif is_elite_active:
		var pulse := (sin(anim_time * 7.0) + 1.0) * 0.5
		border_col = temp_col.lerp(Color(1.0, 0.82, 0.25), 0.4 + pulse * 0.4)
	draw_rect(base_rect, border_col, false, 2.0)

	# 2. 符文石之間的能量導線 (連接 1 -> 2 -> 3)
	var r1_lit := (res >= 35.0) or is_elite_active or (judge_result_state == 1)
	var r2_lit := (res >= 75.0) or is_elite_active or (judge_result_state == 1)
	var r3_lit := (res >= 100.0) or (judge_result_state == 1)

	var line1_col := Color(1.0, 0.78, 0.25, 0.85) if (r1_lit and r2_lit) else Color(0.25, 0.3, 0.42, 0.7)
	var line2_col := Color(1.0, 0.88, 0.3, 0.95) if r3_lit else (
		Color(1.0, 0.55, 0.2, 0.75) if is_judging else Color(0.25, 0.3, 0.42, 0.7)
	)
	draw_line(centers[0] + shake_offset, centers[1] + shake_offset, line1_col, 3.0)
	draw_line(centers[1] + shake_offset, centers[2] + shake_offset, line2_col, 3.0)

	# 3. 繪製三枚遠古符文石 (六角晶石 + 內部幾何符文刻印)
	var rune_states := [r1_lit, r2_lit, r3_lit]
	for i in range(3):
		var c: Vector2 = centers[i] + shake_offset
		var is_lit: bool = rune_states[i]
		var fl: float = rune_flash[i]

		# 若正在進行第 3 枚符文開獎共鳴演出，第 3 枚符文石進行由快到慢的「魔力脈衝閃爍」
		var judging_pulse := 0.0
		if i == 2 and is_judging:
			var progress := clampf(judge_timer / judge_duration, 0.0, 1.0)
			# 頻率由快漸慢，營造封印衝擊的緊張感
			var freq := lerpf(38.0, 12.0, progress)
			judging_pulse = (sin(judge_timer * freq) + 1.0) * 0.5
			is_lit = judging_pulse > 0.35

		_draw_rune_stone(c, i, is_lit, fl, temp_col, judging_pulse)

	# 4. 下方「符文共鳴度 (0% ~ 100%)」能量槽與動態提示文字
	var bar_rect := Rect2(14 + shake_offset.x, 47 + shake_offset.y, size.x - 28, 15)
	draw_rect(bar_rect, Color(0.04, 0.05, 0.08, 0.95))
	var fill_ratio := clampf(res / 100.0, 0.0, 1.0)
	if fill_ratio > 0.0:
		var fill_w := (bar_rect.size.x - 2.0) * fill_ratio
		draw_rect(Rect2(bar_rect.position.x + 1.0, bar_rect.position.y + 1.0, fill_w, bar_rect.size.y - 2.0), temp_col.lerp(Color.WHITE, 0.15))
	draw_rect(bar_rect, Color(0.45, 0.52, 0.68, 0.85), false, 1.2)

	var font := ThemeDB.fallback_font
	if ThemeDB.get_default_theme() != null and ThemeDB.get_default_theme().default_font != null:
		font = ThemeDB.get_default_theme().default_font

	if font != null:
		var status_text := ""
		var text_col := Color(0.95, 0.97, 1.0)
		if is_judging:
			status_text = "⚡ 第三符文・共鳴衝擊中... ⚡"
			text_col = Color(1.0, 0.92, 0.3)
		elif judge_result_state == 1:
			status_text = "🔥 三符文覺醒！BOSS RUSH 爆發！ 🔥"
			text_col = Color(1.0, 0.95, 0.2)
		elif judge_result_state == 2:
			status_text = "🔮 封印殘響！魔力灌注共鳴槽！"
			text_col = Color(0.65, 0.92, 1.0)
		elif res >= 100.0:
			status_text = "👑 共鳴滿溢 100%！擊破菁英必進 RUSH！"
			text_col = Color(1.0, 0.92, 0.25)
		elif GameManager.is_current_enemy_elite:
			var chance_pct := int(round(GameManager.get_effective_rush_chance() * 100.0))
			status_text = "🔥 雙符文聽牌！擊破覺醒率: %d%% (共鳴 %.0f%%)" % [chance_pct, res]
			text_col = Color(1.0, 0.85, 0.35)
		else:
			var chance_pct := int(round(GameManager.get_effective_rush_chance() * 100.0))
			status_text = "🔮 符文共鳴: %.0f%%  (下次菁英覺醒率 %d%%)" % [res, chance_pct]

		draw_string(
			font,
			Vector2(bar_rect.position.x + 6, bar_rect.position.y + 12),
			status_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			bar_rect.size.x - 12,
			11,
			text_col
		)

	# 5. 繪製飛行中的魔力魂火粒子
	for orb in soul_orbs:
		var t: float = clampf(float(orb["t"]), 0.0, 1.0)
		var p0: Vector2 = orb["from"]
		var p1: Vector2 = orb["ctrl"]
		var p2: Vector2 = orb["to"]
		var pos := (1.0 - t) * (1.0 - t) * p0 + 2.0 * (1.0 - t) * t * p1 + t * t * p2
		var c_orb: Color = orb["color"]
		draw_circle(pos, 7.5, Color(c_orb.r, c_orb.g, c_orb.b, 0.35))
		draw_circle(pos, 4.2, Color.WHITE.lerp(c_orb, 0.5))

func _draw_rune_stone(center: Vector2, idx: int, is_lit: bool, flash: float, temp_col: Color, judging_pulse: float) -> void:
	var radius := 17.5 if idx < 2 else 19.5
	var pts := PackedVector2Array()
	for a_i in range(6):
		var ang := -PI * 0.5 + a_i * (TAU / 6.0)
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	pts.append(pts[0])

	# 外圈光暈
	if is_lit or flash > 0.0 or judging_pulse > 0.0:
		var glow_alpha := clampf((0.35 if is_lit else 0.0) + flash * 0.5 + judging_pulse * 0.45, 0.0, 0.9)
		var glow_col := Color(1.0, 0.82, 0.22, glow_alpha) if idx == 2 else Color(temp_col.r, temp_col.g, temp_col.b, glow_alpha)
		draw_circle(center, radius + 4.5, glow_col)

	# 符文石本體底色
	var stone_col := Color(0.14, 0.16, 0.24)
	if is_lit:
		stone_col = (Color(0.45, 0.22, 0.08) if idx == 2 else Color(0.18, 0.24, 0.38)).lerp(temp_col, 0.35)
	if flash > 0.0:
		stone_col = stone_col.lerp(Color.WHITE, flash * 0.7)
	if idx == 2 and judge_result_state == 2:
		# 封印未破時短暫泛灰藍
		stone_col = Color(0.18, 0.22, 0.30)

	var poly_pts := pts.slice(0, 6)
	draw_colored_polygon(poly_pts, stone_col)

	var rim_col := Color(1.0, 0.88, 0.32) if is_lit else Color(0.38, 0.44, 0.56)
	if flash > 0.0:
		rim_col = rim_col.lerp(Color.WHITE, flash)
	draw_polyline(pts, rim_col, 2.2)

	# 內部古文字幾何紋路 (依 idx 繪製不同古符文：0=炎之三角印, 1=雷之雙翼印, 2=天罰星芒印)
	var glyph_col := (Color(1.0, 0.95, 0.55) if idx == 2 else Color(0.55, 0.95, 1.0).lerp(temp_col, 0.5)) if is_lit else Color(0.32, 0.36, 0.46)
	if flash > 0.0:
		glyph_col = glyph_col.lerp(Color.WHITE, flash)

	match idx:
		0:
			# 炎之古符文 (上指三角 + 貫穿豎紋)
			draw_line(center + Vector2(0, -9), center + Vector2(-8, 6), glyph_col, 2.2)
			draw_line(center + Vector2(-8, 6), center + Vector2(8, 6), glyph_col, 2.2)
			draw_line(center + Vector2(8, 6), center + Vector2(0, -9), glyph_col, 2.2)
			draw_line(center + Vector2(0, -11), center + Vector2(0, 10), glyph_col, 2.0)
		1:
			# 雷之古符文 (閃電折線 + 橫紋)
			draw_line(center + Vector2(4, -10), center + Vector2(-6, 0), glyph_col, 2.2)
			draw_line(center + Vector2(-6, 0), center + Vector2(5, 0), glyph_col, 2.2)
			draw_line(center + Vector2(5, 0), center + Vector2(-4, 10), glyph_col, 2.2)
		2:
			# 天罰主符文 (菱形核心 + 十字星芒)
			draw_line(center + Vector2(0, -11), center + Vector2(0, 11), glyph_col, 2.4)
			draw_line(center + Vector2(-11, 0), center + Vector2(11, 0), glyph_col, 2.4)
			draw_line(center + Vector2(0, -7), center + Vector2(7, 0), glyph_col, 2.0)
			draw_line(center + Vector2(7, 0), center + Vector2(0, 7), glyph_col, 2.0)
			draw_line(center + Vector2(0, 7), center + Vector2(-7, 0), glyph_col, 2.0)
			draw_line(center + Vector2(-7, 0), center + Vector2(0, -7), glyph_col, 2.0)
