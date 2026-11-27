class_name SkillTreePanelUI
extends RefCounted

signal floating_text_requested(pos: Vector2, text: String, col: Color)

var skill_list_vbox: VBoxContainer
var battle_skill_icons: Array[IconSlot] = []
var tab_skill_icons: Array[IconSlot] = []

func setup(p_skill_list_vbox: VBoxContainer, p_battle_viewport: Control) -> void:
	skill_list_vbox = p_skill_list_vbox

	var battle_skill_bar := HBoxContainer.new()
	battle_skill_bar.position = Vector2(20, 14)
	battle_skill_bar.add_theme_constant_override("separation", 8)
	p_battle_viewport.add_child(battle_skill_bar)

	battle_skill_icons.clear()
	for i in range(GameManager.skills.size()):
		var icon := IconSlot.new(Vector2(46, 46))
		icon.setup_skill(GameManager.skills[i])
		icon.tooltip_text = GameManager.skills[i].skill_name
		battle_skill_bar.add_child(icon)
		battle_skill_icons.append(icon)

func update_cooldown_icons(skill_idx: int, skill: SkillData) -> void:
	if skill_idx < battle_skill_icons.size() and is_instance_valid(battle_skill_icons[skill_idx]):
		battle_skill_icons[skill_idx].update_cooldown(skill)
	if skill_idx < tab_skill_icons.size() and is_instance_valid(tab_skill_icons[skill_idx]):
		tab_skill_icons[skill_idx].update_cooldown(skill)

func refresh() -> void:
	if skill_list_vbox == null:
		return

	# 同步更新戰鬥畫面左上角的技能圖示列
	for i in range(mini(battle_skill_icons.size(), GameManager.skills.size())):
		if is_instance_valid(battle_skill_icons[i]):
			battle_skill_icons[i].setup_skill(GameManager.skills[i])

	for c in skill_list_vbox.get_children():
		c.queue_free()
	tab_skill_icons.clear()
	tab_skill_icons.resize(GameManager.skills.size())

	# 顯示目前可用技能點數橫幅與「重置技能」按鈕
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	skill_list_vbox.add_child(header_row)

	var sp_header := Label.new()
	sp_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_header.text = "📘 可用技能點: %d 點  （每升 1 級獲得 1 點）" % GameManager.skill_points
	sp_header.add_theme_font_size_override("font_size", 14)
	sp_header.add_theme_color_override(
		"font_color",
		Color(0.45, 0.95, 0.6) if GameManager.skill_points > 0 else Color(0.75, 0.78, 0.85)
	)
	header_row.add_child(sp_header)

	var spent_sp := GameManager.get_spent_skill_points()
	var reset_btn := Button.new()
	reset_btn.custom_minimum_size = Vector2(140, 32)
	reset_btn.add_theme_font_size_override("font_size", 13)
	reset_btn.text = ("🔄 重置技能 (+%d點)" % spent_sp) if spent_sp > 0 else "🔄 重置技能"
	reset_btn.disabled = (spent_sp <= 0)
	reset_btn.pressed.connect(func():
		var refunded := GameManager.reset_skills()
		if refunded > 0:
			floating_text_requested.emit(Vector2(280, 260), "🔄 技能已重置！退回 %d 點技能點" % refunded, Color(0.45, 0.9, 1.0))
	)
	header_row.add_child(reset_btn)

	# 依三大技能流派分類顯示：狂暴、鐵衛、戰術
	var categories := [
		SkillData.Category.BERSERK,
		SkillData.Category.IRON_GUARD,
		SkillData.Category.TACTICS
	]
	var cat_titles := {
		SkillData.Category.BERSERK: "🔥【狂暴】— 爆發輸出與致命暴擊",
		SkillData.Category.IRON_GUARD: "🛡️【鐵衛】— 聖光恢復與銅牆鐵壁",
		SkillData.Category.TACTICS: "⚡【戰術】— 武技專精與疾風攻速"
	}
	var cat_colors := {
		SkillData.Category.BERSERK: Color(1.0, 0.48, 0.35),
		SkillData.Category.IRON_GUARD: Color(0.38, 0.9, 0.58),
		SkillData.Category.TACTICS: Color(0.4, 0.82, 1.0)
	}

	for cat in categories:
		var cat_lbl := Label.new()
		cat_lbl.text = cat_titles[cat]
		cat_lbl.add_theme_font_size_override("font_size", 14)
		cat_lbl.add_theme_color_override("font_color", cat_colors[cat])
		skill_list_vbox.add_child(cat_lbl)

		for i in range(GameManager.skills.size()):
			var s: SkillData = GameManager.skills[i]
			if s.category != cat:
				continue

			var panel := PanelContainer.new()

			var margin := MarginContainer.new()
			margin.add_theme_constant_override("margin_left", 8)
			margin.add_theme_constant_override("margin_top", 6)
			margin.add_theme_constant_override("margin_right", 8)
			margin.add_theme_constant_override("margin_bottom", 6)
			panel.add_child(margin)

			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 12)
			margin.add_child(hbox)

			# 技能視覺圖示槽 (含即時冷卻動畫)
			var icon := IconSlot.new(Vector2(54, 54))
			icon.setup_skill(s)
			hbox.add_child(icon)
			tab_skill_icons[i] = icon

			var level_unlocked := (GameManager.level >= s.required_level)

			var vbox := VBoxContainer.new()
			vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			var title := Label.new()
			var req_tag := "" if s.is_learned() else ("  [需勇者 Lv.%d]" % s.required_level)
			title.text = "%s  (Lv.%d)%s" % [s.skill_name, s.level, req_tag]
			if s.is_learned():
				title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
			elif level_unlocked:
				title.add_theme_color_override("font_color", Color(0.88, 0.9, 0.95))
			else:
				title.add_theme_color_override("font_color", Color(0.95, 0.45, 0.45))

			var desc := Label.new()
			desc.text = s.get_display_desc()
			desc.add_theme_font_size_override("font_size", 12)
			desc.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
			vbox.add_child(title)
			vbox.add_child(desc)

			var btn := Button.new()
			var cost := s.get_upgrade_cost()
			btn.custom_minimum_size = Vector2(120, 42)
			if not level_unlocked:
				btn.text = "🔒 需 Lv.%d" % s.required_level
				btn.disabled = true
			else:
				btn.text = "%s (%d點)" % [("學習" if s.level == 0 else "升級"), cost]
				btn.disabled = GameManager.skill_points < cost
			var idx := i
			btn.pressed.connect(func(): GameManager.upgrade_skill(idx))

			hbox.add_child(vbox)
			hbox.add_child(btn)
			skill_list_vbox.add_child(panel)
