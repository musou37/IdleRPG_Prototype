class_name DebugToolbarUI
extends RefCounted

const MAX_LOG_LINES := 150
const TRIM_THRESHOLD := 200

var log_panel: PanelContainer
var log_label: RichTextLabel
var debug_mode_btn: Button
var rune_toggle_btn: Button
var debug_chest_test_idx: int = 0
var _log_history: Array[String] = []

func setup(
	p_battle_viewport: Control,
	p_log_panel: PanelContainer,
	p_log_label: RichTextLabel,
	p_arena: Node2D,
	p_rune_resonance_ui: Control,
	p_rush_chest_cut_in: Control,
	on_refresh_all_ui: Callable,
	on_spawn_enemy_if_not_elite: Callable,
	on_force_spawn_enemy: Callable,
	on_reset_game: Callable,
	on_spawn_floating_text: Callable
) -> void:
	log_panel = p_log_panel
	log_label = p_log_label
	log_panel.visible = false

	# 1. 在戰鬥畫面右上角建立「除錯模式」切換按鈕
	debug_mode_btn = Button.new()
	debug_mode_btn.text = "🛠️ 除錯模式: 關"
	debug_mode_btn.position = Vector2(565, 14)
	debug_mode_btn.custom_minimum_size = Vector2(135, 36)
	debug_mode_btn.add_theme_font_size_override("font_size", 13)
	debug_mode_btn.pressed.connect(func():
		log_panel.visible = not log_panel.visible
		debug_mode_btn.text = "🛠️ 除錯模式: 開" if log_panel.visible else "🛠️ 除錯模式: 關"
		if log_panel.visible:
			debug_mode_btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		else:
			debug_mode_btn.remove_theme_color_override("font_color")
	)
	p_battle_viewport.add_child(debug_mode_btn)

	# 2. 在右上角除錯按鈕下方提供「🔮 符文共鳴: 開 / 關(舊版)」一鍵切換按鈕
	rune_toggle_btn = Button.new()
	rune_toggle_btn.position = Vector2(565, 54)
	rune_toggle_btn.custom_minimum_size = Vector2(135, 32)
	rune_toggle_btn.add_theme_font_size_override("font_size", 12)
	update_rune_toggle_btn_style()
	rune_toggle_btn.pressed.connect(func():
		GameManager.use_rune_resonance_system = not GameManager.use_rune_resonance_system
		if p_rune_resonance_ui != null:
			p_rune_resonance_ui.visible = GameManager.use_rune_resonance_system and not GameManager.is_boss_rush
		update_rune_toggle_btn_style()
		p_arena.queue_redraw()
		on_refresh_all_ui.call()
		append_log("🔮 [系統切換] 已切換為【%s】！" % ("遠古符文石共鳴系統 (方案1+2)" if GameManager.use_rune_resonance_system else "舊版純機率觸發模式"))
	)
	p_battle_viewport.add_child(rune_toggle_btn)

	# 3. 將 LogPanel 內部升級為包含快捷除錯按鈕 + 戰鬥文字紀錄
	var margin: MarginContainer = log_panel.get_node("Margin")
	margin.remove_child(log_label)

	var debug_vbox := VBoxContainer.new()
	debug_vbox.add_theme_constant_override("separation", 6)
	margin.add_child(debug_vbox)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	debug_vbox.add_child(toolbar)

	var title_lbl := Label.new()
	title_lbl.text = "🐞 除錯紀錄與測試工具"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	toolbar.add_child(title_lbl)

	_add_tool_btn(toolbar, "+500 金幣", func():
		GameManager.add_gold(500)
		append_log("🛠️ [除錯] 獲得 500 金幣")
	)

	_add_tool_btn(toolbar, "+1 等級", func():
		GameManager.add_exp(GameManager.get_max_exp())
		on_refresh_all_ui.call()
	)

	_add_tool_btn(toolbar, "+10 擊殺", func():
		GameManager.kill_count += 10
		on_force_spawn_enemy.call()
		on_refresh_all_ui.call()
		append_log("🛠️ [除錯] 累計擊殺 +10（目前 %d 隻）" % GameManager.kill_count)
	)

	_add_tool_btn(toolbar, "必出菁英", func():
		GameManager.next_is_elite = true
		on_refresh_all_ui.call()
		append_log("🛠️ [除錯] 已預約下一隻怪物為【菁英怪】！")
	)

	_add_tool_btn(toolbar, "🔮 +50%共鳴", func():
		GameManager.add_rune_resonance(50.0)
		on_refresh_all_ui.call()
		append_log("🛠️ [除錯] 符文共鳴度 +50%%（目前 %.0f%%，下次覺醒率 %d%%）" % [GameManager.rune_resonance, int(round(GameManager.get_effective_rush_chance() * 100.0))])
	)

	_add_tool_btn(toolbar, "🎰 觸發RUSH", func():
		GameManager.start_boss_rush(15.0)
		on_spawn_floating_text.call(p_arena.enemy_pos + Vector2(-60, -120), "🔥 BOSS RUSH FEVER! 🔥", Color(1.0, 0.85, 0.2))
		on_spawn_enemy_if_not_elite.call()
		on_refresh_all_ui.call()
	)

	_add_tool_btn(toolbar, "🎁 測寶箱", func():
		var test_kills_list := [4, 7, 12, 22] # 依序測試：4殺(華麗2件)、7殺(奢華3件)、12殺(究極4件)、22殺(究極5件)
		var tk: int = test_kills_list[debug_chest_test_idx % test_kills_list.size()]
		debug_chest_test_idx += 1
		var reward := GameManager.generate_rush_chest_reward(tk)
		if p_rush_chest_cut_in != null:
			p_rush_chest_cut_in.play_chest_cut_in(reward)
		append_log("🛠️ [除錯] 測試模擬 %d KILL 結算 -> 獲得【%s】（噴出 %d 件裝備）！" % [tk, reward.get("chest_name", ""), reward.get("items", []).size()])
	)

	_add_tool_btn(toolbar, "💾 存檔", func():
		if GameManager.save_game():
			on_spawn_floating_text.call(Vector2(320, 260), "💾 進度已儲存！", Color(0.4, 1.0, 0.6))
			append_log("💾 [存檔] 遊戲進度已手動儲存至本機。")
	)

	_add_tool_btn(toolbar, "🗑️ 重置進度", func():
		on_reset_game.call()
	)

	var btn_art := Button.new()
	btn_art.text = "🎨 美術: 正式圖素"
	btn_art.add_theme_font_size_override("font_size", 12)
	btn_art.pressed.connect(func():
		AssetLoader.use_custom_assets = not AssetLoader.use_custom_assets
		AssetLoader.clear_cache()
		btn_art.text = "🎨 美術: 正式圖素" if AssetLoader.use_custom_assets else "🎨 美術: 原生備案"
		p_arena.queue_redraw()
		on_refresh_all_ui.call()
		append_log("🎨 [美術] 已切換為【%s】模式（支援隨時覆蓋 assets/ 內的 PNG 圖檔）！" % ("正式美術素材" if AssetLoader.use_custom_assets else "原生程式幾何備案"))
	)
	toolbar.add_child(btn_art)

	_add_tool_btn(toolbar, "清空紀錄", func():
		clear_log()
	)

	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	debug_vbox.add_child(log_label)

func _add_tool_btn(parent: Container, label_text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 12)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

func update_rune_toggle_btn_style() -> void:
	if rune_toggle_btn == null:
		return
	if GameManager.use_rune_resonance_system:
		rune_toggle_btn.text = "🔮 符文共鳴: 開"
		rune_toggle_btn.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	else:
		rune_toggle_btn.text = "🔮 符文共鳴: 關(舊版)"
		rune_toggle_btn.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))

func append_log(msg: String) -> void:
	if log_label == null:
		return
	_log_history.append(msg)
	if _log_history.size() > TRIM_THRESHOLD:
		_log_history = _log_history.slice(_log_history.size() - MAX_LOG_LINES)
		log_label.clear()
		log_label.append_text("\n".join(_log_history) + "\n")
	else:
		log_label.append_text(msg + "\n")

func clear_log() -> void:
	_log_history.clear()
	if log_label != null:
		log_label.clear()
