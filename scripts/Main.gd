extends Control

@onready var battle_viewport: Control = $BattleViewport
@onready var arena: Node2D = $BattleViewport/BattleArena
@onready var stage_label: Label = $BattleViewport/StageBanner/StageLabel
@onready var hero_hp_label: Label = $BattleViewport/HeroHUD/HPLabel
@onready var hero_hp_bar: ProgressBar = $BattleViewport/HeroHUD/HPBar
@onready var hero_atk_bar: ProgressBar = $BattleViewport/HeroHUD/AtkBar
@onready var enemy_name_label: Label = $BattleViewport/EnemyHUD/NameLabel
@onready var enemy_hp_label: Label = $BattleViewport/EnemyHUD/HPLabel
@onready var enemy_hp_bar: ProgressBar = $BattleViewport/EnemyHUD/HPBar
@onready var enemy_atk_bar: ProgressBar = $BattleViewport/EnemyHUD/AtkBar

@onready var stats_label: Label = $BottomPanel/VBox/HeroStatsPanel/Margin/VBox/StatsLabel
@onready var exp_bar: ProgressBar = $BottomPanel/VBox/HeroStatsPanel/Margin/VBox/ExpBar
@onready var equip_list_vbox: VBoxContainer = $BottomPanel/VBox/MainTabs/裝備與背包/Scroll/VBox/EquippedBox
@onready var inv_list_vbox: VBoxContainer = $BottomPanel/VBox/MainTabs/裝備與背包/Scroll/VBox/InventoryBox
@onready var forge_btn: Button = $BottomPanel/VBox/MainTabs/裝備與背包/Scroll/VBox/HeaderRow/ForgeBtn
@onready var auto_equip_btn: Button = $BottomPanel/VBox/MainTabs/裝備與背包/Scroll/VBox/InvHeaderRow/AutoEquipBtn
@onready var auto_sell_btn: Button = $BottomPanel/VBox/MainTabs/裝備與背包/Scroll/VBox/InvHeaderRow/AutoSellBtn
@onready var skill_list_vbox: VBoxContainer = $BottomPanel/VBox/MainTabs/技能學習/Scroll/SkillBox
@onready var log_panel: PanelContainer = $BottomPanel/VBox/LogPanel
@onready var log_label: RichTextLabel = $BottomPanel/VBox/LogPanel/Margin/LogRichText

# 戰鬥即時狀態
var hero_hp: int = 120
var hero_atk_timer: float = 0.0
var is_reviving: bool = false
var revive_timer: float = 0.0
const REVIVE_DURATION: float = 5.0

var enemy_name: String = "史萊姆"
var enemy_max_hp: int = 45
var enemy_hp: int = 45
var enemy_atk: int = 6
var enemy_aspd: float = 1.0 # 怪物攻速固定為 1.0 次/秒，不再成長
var enemy_combo_rate: float = 0.05 # 敵方連擊率 (初始 5%)
var enemy_direct_dmg: int = 0 # 敵方直接傷害 (初始 0，無視減免)
var enemy_dodge_rate: float = 0.0 # 敵方迴避率 (初始 0%)
var enemy_atk_timer: float = 0.0
var enemy_is_elite: bool = false
var current_enemy_spawn_id: int = 0 # 每次生成新怪遞增，防止上隻怪的延遲連擊跨怪偷打

# 子面板控制器 (模組化管理裝備背包、技能樹、除錯工具列與戰鬥紀錄)
var equipment_panel_ui := EquipmentPanelUI.new()
var skill_tree_panel_ui := SkillTreePanelUI.new()
var debug_toolbar_ui := DebugToolbarUI.new()

# 🎰 BOSS RUSH 炫耀擊殺計數器 UI 與全畫面最上層大絕招 / 寶箱 Cut-In
var rush_counter_panel: PanelContainer = null
var rush_counter_num_lbl: Label = null
var rush_counter_sub_lbl: Label = null
var rush_counter_tween: Tween = null
var rush_counter_style: StyleBoxFlat = null
var boss_rush_cut_in: BossRushCutIn = null
var rush_chest_cut_in: RushChestCutIn = null
var _last_rush_tenths: int = -1

# 🔮 遠古符文石共鳴祭壇 UI 與開獎暫停狀態
var rune_resonance_ui: RuneResonanceUI = null
var is_rune_judging_pause: bool = false
var last_hit_was_crit_or_skill: bool = false

func _ready() -> void:
	_setup_tooltip_theme()

	# 初始化裝備面板、技能樹面板、BOSS RUSH 舞台特效與除錯工具列
	equipment_panel_ui.setup(equip_list_vbox, inv_list_vbox, forge_btn, auto_equip_btn, auto_sell_btn)
	equipment_panel_ui.floating_text_requested.connect(_spawn_floating_text)

	skill_tree_panel_ui.setup(skill_list_vbox, battle_viewport)
	skill_tree_panel_ui.floating_text_requested.connect(_spawn_floating_text)

	_setup_boss_rush_counter_ui()

	debug_toolbar_ui.setup(
		battle_viewport,
		log_panel,
		log_label,
		arena,
		rune_resonance_ui,
		rush_chest_cut_in,
		_refresh_all_ui,
		func():
			if not enemy_is_elite:
				_spawn_enemy(),
		_spawn_enemy,
		_reset_game_and_battle_state,
		_spawn_floating_text
	)

	GameManager.stats_changed.connect(_on_stats_changed)
	GameManager.gold_changed.connect(func(_g): _update_header_and_buttons())
	GameManager.exp_changed.connect(func(_e, _m, _l): _update_header_and_buttons())
	GameManager.equipment_changed.connect(equipment_panel_ui.refresh)
	GameManager.skills_changed.connect(skill_tree_panel_ui.refresh)
	GameManager.combat_log_added.connect(_append_log)
	GameManager.boss_rush_started.connect(_on_boss_rush_started)
	GameManager.boss_rush_ended.connect(_on_boss_rush_ended)

	hero_hp = GameManager.get_total_max_hp()
	_spawn_enemy()
	_refresh_all_ui()
	_append_log("⚔️ 歡迎來到 Idle RPG！進度自動儲存已啟用。")

	# 建立每 5 秒定期自動存檔 Timer
	var auto_save_timer := Timer.new()
	auto_save_timer.wait_time = 5.0
	auto_save_timer.autostart = true
	auto_save_timer.timeout.connect(func():
		GameManager.save_game()
	)
	add_child(auto_save_timer)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		GameManager.save_game()

func _setup_tooltip_theme() -> void:
	# 加深全局 Tooltip 背板顏色為高不透明度的深色面板，避免背後物件干擾閱讀
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.11, 0.98) # 98% 不透明深藍黑底色
	style.border_color = Color(0.55, 0.62, 0.78, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_top = 10
	style.content_margin_right = 12
	style.content_margin_bottom = 10
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	style.shadow_size = 6

	var default_theme := ThemeDB.get_default_theme()
	if default_theme != null:
		default_theme.set_stylebox("panel", "TooltipPanel", style)
		default_theme.set_color("font_color", "TooltipLabel", Color(0.96, 0.97, 1.0))
		default_theme.set_color("font_shadow_color", "TooltipLabel", Color(0.0, 0.0, 0.0, 0.8))

func _setup_boss_rush_counter_ui() -> void:
	rush_counter_panel = PanelContainer.new()
	rush_counter_panel.visible = false
	rush_counter_panel.custom_minimum_size = Vector2(220, 74)
	rush_counter_panel.position = Vector2(250, 56) # 置中於舞台上方 (720 / 2 - 110 = 250)
	rush_counter_panel.pivot_offset = Vector2(110, 37)
	rush_counter_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	rush_counter_style = StyleBoxFlat.new()
	rush_counter_style.bg_color = Color(0.18, 0.05, 0.08, 0.95)
	rush_counter_style.border_color = Color(1.0, 0.82, 0.18, 1.0)
	rush_counter_style.set_border_width_all(3)
	rush_counter_style.set_corner_radius_all(12)
	rush_counter_style.content_margin_left = 14
	rush_counter_style.content_margin_top = 6
	rush_counter_style.content_margin_right = 14
	rush_counter_style.content_margin_bottom = 6
	rush_counter_style.shadow_color = Color(1.0, 0.45, 0.05, 0.55)
	rush_counter_style.shadow_size = 10
	rush_counter_panel.add_theme_stylebox_override("panel", rush_counter_style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rush_counter_panel.add_child(vbox)

	rush_counter_num_lbl = Label.new()
	rush_counter_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rush_counter_num_lbl.text = "0 KILL"
	rush_counter_num_lbl.add_theme_font_size_override("font_size", 34)
	rush_counter_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.2))
	rush_counter_num_lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.02, 0.0))
	rush_counter_num_lbl.add_theme_constant_override("outline_size", 6)
	vbox.add_child(rush_counter_num_lbl)

	rush_counter_sub_lbl = Label.new()
	rush_counter_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rush_counter_sub_lbl.text = "🔥 狂熱開戰！"
	rush_counter_sub_lbl.add_theme_font_size_override("font_size", 13)
	rush_counter_sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
	rush_counter_sub_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	rush_counter_sub_lbl.add_theme_constant_override("outline_size", 3)
	vbox.add_child(rush_counter_sub_lbl)

	battle_viewport.add_child(rush_counter_panel)

	# 建立遠古符文石共鳴祭壇 UI (置於戰鬥舞台中央上方，BOSS RUSH 期間自動隱藏讓位給擊殺計數器)
	rune_resonance_ui = RuneResonanceUI.new()
	rune_resonance_ui.position = Vector2(205, 52)
	rune_resonance_ui.visible = GameManager.use_rune_resonance_system
	battle_viewport.add_child(rune_resonance_ui)

	# 建立最上層全畫面大絕招 Cut-In 圖層 (CanvasLayer layer = 100，跨在全螢幕正中央且暫停遊戲演出)
	var cut_in_layer := CanvasLayer.new()
	cut_in_layer.layer = 100
	cut_in_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cut_in_layer)

	boss_rush_cut_in = BossRushCutIn.new()
	cut_in_layer.add_child(boss_rush_cut_in)

	rush_chest_cut_in = RushChestCutIn.new()
	cut_in_layer.add_child(rush_chest_cut_in)

func _on_boss_rush_started(_duration: float) -> void:
	if arena != null:
		arena.is_boss_rush = true
		arena.queue_redraw()

	if boss_rush_cut_in != null:
		boss_rush_cut_in.play_cut_in()

	if rush_counter_tween != null and rush_counter_tween.is_valid():
		rush_counter_tween.kill()

	if rune_resonance_ui != null:
		rune_resonance_ui.visible = false

	rush_counter_panel.visible = true
	rush_counter_panel.modulate = Color(1, 1, 1, 1)
	rush_counter_panel.scale = Vector2(0.4, 0.4)
	rush_counter_style.bg_color = Color(0.20, 0.05, 0.08, 0.95)
	rush_counter_style.border_color = Color(1.0, 0.82, 0.18, 1.0)
	rush_counter_num_lbl.text = "0 KILL"
	rush_counter_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.2))
	rush_counter_sub_lbl.text = "🔥 狂熱開戰！"

	rush_counter_tween = create_tween()
	rush_counter_tween.tween_property(rush_counter_panel, "scale", Vector2(1.12, 1.12), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rush_counter_tween.tween_property(rush_counter_panel, "scale", Vector2(1.0, 1.0), 0.12)

func _bump_boss_rush_counter() -> void:
	if rush_counter_panel == null:
		return
	var cnt := GameManager.boss_rush_kill_count
	rush_counter_num_lbl.text = "%d KILL" % cnt

	# 依擊殺數給予熱血評語
	if cnt >= 10:
		rush_counter_sub_lbl.text = "👑 神乎其技！無雙暴走連斬！"
		rush_counter_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.85))
	elif cnt >= 6:
		rush_counter_sub_lbl.text = "💎 大豐收！寶物狂噴停不下來！"
		rush_counter_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.15))
	elif cnt >= 3:
		rush_counter_sub_lbl.text = "🔥 連斬氣勢如虹！繼續衝刺！"
		rush_counter_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.2))
	else:
		rush_counter_sub_lbl.text = "⚡ 首殺突破！乘勝追擊！"
		rush_counter_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.2))

	if rush_counter_tween != null and rush_counter_tween.is_valid():
		rush_counter_tween.kill()
	rush_counter_panel.modulate = Color(1, 1, 1, 1)
	rush_counter_panel.scale = Vector2(1.30, 1.30)
	rush_counter_tween = create_tween()
	rush_counter_tween.tween_property(rush_counter_panel, "scale", Vector2(1.0, 1.0), 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _on_boss_rush_ended() -> void:
	if boss_rush_cut_in != null:
		boss_rush_cut_in.force_stop()

	var cnt := GameManager.boss_rush_kill_count
	# 依 RUSH 期間擊殺數發放額外 RUSH 寶箱 (3~5殺: 華麗寶箱, 6~9殺: 奢華寶箱, 10殺以上: 究極寶箱)
	var reward := GameManager.generate_rush_chest_reward(cnt)
	if reward.get("has_chest", false) and rush_chest_cut_in != null:
		rush_chest_cut_in.play_chest_cut_in(reward)
		var items_arr: Array = reward.get("items", [])
		_append_log("🎁 [RUSH 寶箱] 達成 %d KILL！獲得【%s】，開出 %d 件高階神裝！" % [cnt, reward.get("chest_name", ""), items_arr.size()])

	if rush_counter_panel == null or not rush_counter_panel.visible:
		return
	if rush_counter_tween != null and rush_counter_tween.is_valid():
		rush_counter_tween.kill()

	# 切換為黃金邊框榮耀結算，依然只保留 N KILL 與熱血結算評語，停留展示 4.5 秒再緩緩淡出
	rush_counter_style.bg_color = Color(0.14, 0.10, 0.03, 0.96)
	rush_counter_style.border_color = Color(1.0, 0.92, 0.35, 1.0)
	rush_counter_num_lbl.text = "%d KILL" % cnt
	rush_counter_num_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.35))

	var rank_str := "👑 傳說連斬！獲【究極寶箱】！" if cnt >= 10 else ("💎 戰果豐碩！獲【奢華寶箱】！" if cnt >= 6 else ("🎁 狂熱突破！獲【華麗寶箱】！" if cnt >= 3 else "⚔️ 狂熱結束！再接再厲！"))
	rush_counter_sub_lbl.text = rank_str

	rush_counter_panel.modulate = Color(1, 1, 1, 1)
	rush_counter_panel.scale = Vector2(1.22, 1.22)

	rush_counter_tween = create_tween()
	rush_counter_tween.tween_property(rush_counter_panel, "scale", Vector2(1.05, 1.05), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rush_counter_tween.tween_interval(4.5)
	rush_counter_tween.tween_property(rush_counter_panel, "modulate:a", 0.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rush_counter_tween.tween_callback(func():
		rush_counter_panel.visible = false
		if rune_resonance_ui != null:
			rune_resonance_ui.visible = GameManager.use_rune_resonance_system and not GameManager.is_boss_rush
	)

func _reset_game_and_battle_state() -> void:
	# 1. 停止可能正在播放的 Cut-In 與計數器動畫
	if boss_rush_cut_in != null:
		boss_rush_cut_in.force_stop()
	if rush_chest_cut_in != null:
		rush_chest_cut_in.force_stop()
	if rush_counter_tween != null and rush_counter_tween.is_valid():
		rush_counter_tween.kill()
	if rush_counter_panel != null:
		rush_counter_panel.visible = false

	# 2. 清除戰場上可能還在飛行的掉落物特效，避免重置後污染新局畫面
	for child in battle_viewport.get_children():
		if child is DroppedItemFX:
			child.queue_free()

	# 3. 重置所有復活、符文開獎暫停與時間倍率狀態
	get_tree().paused = false
	Engine.time_scale = 1.0
	is_reviving = false
	revive_timer = 0.0
	is_rune_judging_pause = false
	hero_atk_timer = 0.0
	hero_atk_bar.value = 0.0
	arena.is_reviving = false
	arena.revive_ratio = 0.0
	arena.is_boss_rush = false

	# 4. 重置全域存檔資料並重新開局
	GameManager.reset_save_data()
	if rune_resonance_ui != null:
		rune_resonance_ui.visible = GameManager.use_rune_resonance_system
		rune_resonance_ui.queue_redraw()
	hero_hp = GameManager.get_total_max_hp()
	_spawn_enemy()
	_refresh_all_ui()
	_spawn_floating_text(Vector2(300, 260), "🗑️ 進度已重置為新局！", Color(1.0, 0.4, 0.4))
	_append_log("🗑️ [存檔] 存檔已清除，進度已重置為全新開局。")

func _process(delta: float) -> void:
	_process_boss_rush(delta)
	_process_combat(delta)
	_process_active_skills(delta)

func _process_boss_rush(delta: float) -> void:
	if GameManager.is_boss_rush:
		Engine.time_scale = 2.0 # 🔥 進入 BOSS RUSH FEVER，整體演出與戰鬥速度提升為 2 倍！
		GameManager.boss_rush_timer -= delta
		arena.is_boss_rush = true
		if GameManager.boss_rush_timer <= 0.0:
			_last_rush_tenths = -1
			GameManager.end_boss_rush()
			arena.is_boss_rush = false
			Engine.time_scale = 1.0 # 結束後恢復正常 1.0 倍速
			_spawn_floating_text(arena.hero_pos + Vector2(0, -85), "🏁 BOSS RUSH 結束", Color(1.0, 0.8, 0.4))
			_update_header_and_buttons()
		else:
			# 僅在 0.1 秒數值變化時才重新格式化頂部字串，減少每幀字串配置開銷
			var cur_tenths := int(GameManager.boss_rush_timer * 10.0)
			if cur_tenths != _last_rush_tenths:
				_last_rush_tenths = cur_tenths
				_update_stage_label_text()
	else:
		arena.is_boss_rush = false
		if Engine.time_scale != 1.0:
			Engine.time_scale = 1.0

func _process_combat(delta: float) -> void:
	# 若正在進行 0.88 秒的「第三符文石・共鳴開獎」演出，暫停雙方普攻讀條以聚焦開獎懸念
	if is_rune_judging_pause:
		return

	# 若勇者正在復活詠唱中：暫停雙方普攻，敵人停止攻擊並維持原血量
	if is_reviving:
		revive_timer += delta
		var progress_ratio := clampf(revive_timer / REVIVE_DURATION, 0.0, 1.0)
		arena.is_reviving = true
		arena.revive_ratio = progress_ratio
		hero_atk_bar.value = progress_ratio * 100.0
		_update_combat_bars()

		if revive_timer >= REVIVE_DURATION:
			is_reviving = false
			revive_timer = 0.0
			arena.is_reviving = false
			arena.revive_ratio = 0.0
			hero_hp = GameManager.get_total_max_hp()
			hero_atk_timer = 0.0
			hero_atk_bar.value = 0.0
			_update_combat_bars()
			_spawn_floating_text(arena.hero_pos + Vector2(0, -85), "✨ 復活完成！HP 全滿", Color(0.35, 1.0, 0.55))
			_append_log("✨ 勇者完成復活詠唱，恢復全部生命並繼續戰鬥！")
		return

	# 勇者普攻讀條
	var h_aspd := GameManager.get_total_aspd()
	hero_atk_timer += delta * h_aspd
	hero_atk_bar.value = clampf(hero_atk_timer * 100.0, 0.0, 100.0)
	if hero_atk_timer >= 1.0:
		hero_atk_timer -= 1.0
		_perform_hero_attack(1.0, false)

	# 怪物普攻讀條
	enemy_atk_timer += delta * enemy_aspd
	enemy_atk_bar.value = clampf(enemy_atk_timer * 100.0, 0.0, 100.0)
	if enemy_atk_timer >= 1.0:
		enemy_atk_timer -= 1.0
		_perform_enemy_attack()

func _process_active_skills(delta: float) -> void:
	for i in range(GameManager.skills.size()):
		var s: SkillData = GameManager.skills[i]
		if not is_reviving and not is_rune_judging_pause and s.is_learned() and s.is_active_skill():
			s.current_cd -= delta
			if s.current_cd <= 0.0:
				s.current_cd = s.cooldown
				_cast_active_skill(s)
		skill_tree_panel_ui.update_cooldown_icons(i, s)

func _cast_active_skill(skill: SkillData) -> void:
	match skill.skill_type:
		SkillData.SkillType.ACTIVE_DAMAGE:
			var dmg_mult := skill.roll_damage_multiplier()
			_append_log("🔥 施放技能【%s】(%.0f%% 傷害)！" % [skill.skill_name, dmg_mult * 100.0])
			_perform_hero_attack(dmg_mult, true)
		SkillData.SkillType.ACTIVE_HEAL:
			var heal_amount := maxi(1, int(round(GameManager.get_total_max_hp() * skill.get_effect_value())))
			hero_hp = mini(GameManager.get_total_max_hp(), hero_hp + heal_amount)
			_update_combat_bars()
			_spawn_floating_text(arena.hero_pos + Vector2(0, -85), "+%d HP" % heal_amount, Color(0.3, 1.0, 0.45))
			_append_log("💚 施放【%s】回復了 %d 點生命！" % [skill.skill_name, heal_amount])

func _perform_hero_attack(dmg_multiplier: float, is_skill: bool, is_combo: bool = false) -> void:
	if is_reviving or is_rune_judging_pause or enemy_hp <= 0:
		return

	arena.trigger_hero_attack()

	# 1~2. 委派給 CombatSystem 進行迴避、暴擊與直傷結算
	var res := CombatSystem.resolve_hero_attack(
		GameManager.get_total_atk(),
		dmg_multiplier,
		GameManager.get_total_crit_rate(),
		GameManager.get_total_crit_dmg(),
		GameManager.get_total_direct_dmg(),
		enemy_dodge_rate
	)
	if res["dodged"]:
		var miss_prefix := "連擊 " if is_combo else ("技能 " if is_skill else "")
		_spawn_floating_text(arena.enemy_pos + Vector2(randf_range(-20, 20), -85 if not is_combo else -112), "💨%s閃避! MISS" % miss_prefix, Color(0.65, 0.88, 1.0))
		_append_log("💨 %s 迴避了勇者的%s！" % [enemy_name, ("技能攻擊" if is_skill else ("連擊普攻" if is_combo else "普通攻擊"))])
	else:
		arena.trigger_enemy_hit(is_skill)

		var is_crit: bool = res["is_crit"]
		last_hit_was_crit_or_skill = is_crit or is_skill
		var final_dmg: int = res["damage"]

		enemy_hp = maxi(0, enemy_hp - final_dmg)
		_update_combat_bars()

		var color := Color(1.0, 0.55, 0.15) if is_skill else (Color(0.35, 0.95, 1.0) if is_combo else (Color(1.0, 0.9, 0.2) if is_crit else Color.WHITE))
		var prefix := ""
		if is_combo:
			prefix += "連擊! "
		if is_skill:
			prefix += "技能! "
		elif is_crit:
			prefix += "暴擊! "
		var y_offset := -112.0 if is_combo else -85.0
		_spawn_floating_text(arena.enemy_pos + Vector2(randf_range(-20, 20), y_offset), "%s-%d" % [prefix, final_dmg], color)

		if enemy_hp <= 0:
			_on_enemy_defeated()
			return

	# 3. 連擊判定：每次進行普通攻擊時有機率再觸發一次普通攻擊（綁定當前怪物編號，防止跨怪鞭屍）
	if not is_skill and not is_combo and enemy_hp > 0:
		if randf() < GameManager.get_total_combo_rate():
			_append_log("⚡ 勇者觸發【連擊】！追加一次普通攻擊！")
			var expected_id := current_enemy_spawn_id
			var combo_tw := create_tween()
			combo_tw.tween_interval(0.14)
			combo_tw.tween_callback(func():
				if expected_id == current_enemy_spawn_id and not is_reviving and not is_rune_judging_pause and enemy_hp > 0:
					_perform_hero_attack(1.0, false, true)
			)

func _perform_enemy_attack(is_combo: bool = false) -> void:
	if is_reviving or is_rune_judging_pause or hero_hp <= 0 or enemy_hp <= 0:
		return

	arena.trigger_enemy_attack()

	# 1~2. 委派給 CombatSystem 進行迴避、防禦、格檔與直傷結算
	var res := CombatSystem.resolve_enemy_attack(
		enemy_atk,
		enemy_direct_dmg,
		GameManager.get_total_def(),
		GameManager.get_total_dodge_rate(),
		GameManager.get_block_chance(),
		GameManager.get_block_reduction()
	)
	if res["dodged"]:
		var miss_prefix := "連擊 " if is_combo else ""
		_spawn_floating_text(arena.hero_pos + Vector2(randf_range(-15, 15), -85 if not is_combo else -112), "🍃%s閃避! MISS" % miss_prefix, Color(0.45, 1.0, 0.65))
		_append_log("🍃 勇者成功【迴避】了 %s 的%s！" % [enemy_name, ("連擊攻擊" if is_combo else "普通攻擊")])
	else:
		arena.trigger_hero_hit()

		var is_blocked: bool = res["is_blocked"]
		var final_dmg: int = res["damage"]

		hero_hp = maxi(0, hero_hp - final_dmg)
		_update_combat_bars()

		var combo_tag := "連擊! " if is_combo else ""
		var y_offset := -112.0 if is_combo else -85.0
		if is_blocked:
			_spawn_floating_text(arena.hero_pos + Vector2(randf_range(-15, 15), y_offset), "🛡️%s格檔! -%d" % [combo_tag, final_dmg], Color(0.45, 0.9, 1.0))
			_append_log("🛡️ 觸發【格檔】！減免 30%% 傷害，僅受到 %d 點傷害。" % final_dmg)
		else:
			_spawn_floating_text(arena.hero_pos + Vector2(randf_range(-15, 15), y_offset), "%s-%d" % [combo_tag, final_dmg], Color(1.0, 0.55, 0.25) if is_combo else Color(1.0, 0.35, 0.35))

		if hero_hp <= 0:
			_on_hero_defeated()
			return

	# 3. 敵方連擊判定：每次進行普通攻擊時有機率再觸發一次普通攻擊（綁定當前怪物編號）
	if not is_combo and not is_reviving and not is_rune_judging_pause and hero_hp > 0 and enemy_hp > 0:
		if randf() < enemy_combo_rate:
			_append_log("⚡ %s 觸發【連擊】！追加一次普通攻擊！" % enemy_name)
			var expected_id := current_enemy_spawn_id
			var enemy_combo_tw := create_tween()
			enemy_combo_tw.tween_interval(0.14)
			enemy_combo_tw.tween_callback(func():
				if expected_id == current_enemy_spawn_id and not is_reviving and not is_rune_judging_pause and hero_hp > 0 and enemy_hp > 0:
					_perform_enemy_attack(true)
			)

func _on_enemy_defeated() -> void:
	GameManager.kill_count += 1
	var tier := GameManager.get_current_tier()
	var rewards := CombatSystem.calculate_defeat_rewards(GameManager.kill_count, enemy_is_elite, GameManager.elite_stat_multiplier)

	GameManager.add_gold(int(rewards["gold"]))
	GameManager.add_exp(int(rewards["exp"]))

	# 掉寶判定：一般怪大幅降低掉寶率 (5%) 與品質；菁英怪 100% 掉落高品質裝備
	var drop_chance: float = rewards["drop_chance"]
	if randf() < drop_chance:
		var source_type: String = rewards["source_type"]
		var drop := GameManager.generate_random_equipment(tier, source_type)
		# 立即寫入背包資料結構（避免動畫期間關閉遊戲漏存檔），待飛行特效抵達背包時再觸發 UI 刷新
		GameManager.inventory.append(drop)
		if enemy_is_elite:
			_append_log("💎 擊敗 %s 爆出了高品質裝備【%s】！" % [enemy_name, drop.item_name])
		else:
			_append_log("🎁 擊敗 %s 爆出了裝備【%s】！" % [enemy_name, drop.item_name])
		_spawn_item_drop_animation(drop, arena.enemy_pos)

	# 🎰 FEVER / BOSS RUSH 判定與統計
	if enemy_is_elite:
		if GameManager.is_boss_rush:
			GameManager.boss_rush_kill_count += 1
			_bump_boss_rush_counter()
			_spawn_floating_text(arena.enemy_pos + Vector2(-30, -90), "🔥 FEVER +1! (計 %d 隻)" % GameManager.boss_rush_kill_count, Color(1.0, 0.85, 0.2))
		elif GameManager.use_rune_resonance_system and rune_resonance_ui != null:
			# 🔮 [新版：方案 1 + 方案 2] 擊敗非狂熱狀態下的菁英怪，觸發 0.88 秒「第三符文石・共鳴覺醒判定」演出！
			if rush_counter_panel != null and rush_counter_panel.visible:
				rush_counter_panel.visible = false
			rune_resonance_ui.visible = true

			var rush_chance := GameManager.get_effective_rush_chance()
			var will_trigger_rush := (randf() < rush_chance) or (GameManager.rune_resonance >= 100.0)
			is_rune_judging_pause = true
			rune_resonance_ui.spawn_soul_orb_from_global(arena.enemy_pos + Vector2(0, -50), 2, Color(1.0, 0.85, 0.2))
			_spawn_floating_text(Vector2(215, 122), "⚡ 第三符文共鳴判定中... (覺醒率 %d%%)" % int(round(rush_chance * 100.0)), Color(1.0, 0.9, 0.3))

			rune_resonance_ui.play_third_rune_judgment(will_trigger_rush, func():
				is_rune_judging_pause = false
				if will_trigger_rush:
					GameManager.start_boss_rush()
					_spawn_floating_text(arena.enemy_pos + Vector2(-60, -120), "🔥 三符文覺醒！BOSS RUSH! 🔥", Color(1.0, 0.9, 0.15))
				else:
					var fail_bonus := 25.0
					GameManager.add_rune_resonance(fail_bonus)
					_spawn_floating_text(Vector2(200, 125), "🔮 封印殘響！共鳴度 +25%% (現 %.0f%%)" % GameManager.rune_resonance, Color(0.55, 0.92, 1.0))
					_append_log("🔮 [符文殘響] 第三符文差一點點覺醒！殘餘魔力灌入石座，共鳴度 +25%%（目前 %.0f%%，下次覺醒率升至 %d%%）！" % [
						GameManager.rune_resonance,
						int(round(GameManager.get_effective_rush_chance() * 100.0))
					])
					if GameManager.rune_resonance >= 100.0:
						_spawn_floating_text(Vector2(185, 150), "👑 共鳴 100% 滿溢！下隻必出菁英且 100% 覺醒！", Color(1.0, 0.92, 0.25))
				_spawn_enemy()
				_update_header_and_buttons()
			)
			return
		else:
			# [舊版備案] 擊敗非狂熱狀態下的菁英怪，直接依機率觸發 BOSS RUSH 模式 (35%)
			if randf() < GameManager.boss_rush_trigger_chance:
				GameManager.start_boss_rush()
				_spawn_floating_text(arena.enemy_pos + Vector2(-60, -120), "🔥 BOSS RUSH FEVER! 🔥", Color(1.0, 0.9, 0.15))

	# 每次擊殺一般怪物時：累積符文共鳴度，並判定下一隻是否觸發為「菁英怪」
	if not enemy_is_elite and not GameManager.is_boss_rush:
		if GameManager.use_rune_resonance_system and rune_resonance_ui != null:
			if rush_counter_panel != null and rush_counter_panel.visible:
				rush_counter_panel.visible = false
			rune_resonance_ui.visible = true

			var res_gain := 12.0 if last_hit_was_crit_or_skill else 6.0
			GameManager.add_rune_resonance(res_gain)
			var orb_col := Color(1.0, 0.65, 0.2) if last_hit_was_crit_or_skill else Color(0.35, 0.85, 1.0)
			rune_resonance_ui.spawn_soul_orb_from_global(arena.enemy_pos + Vector2(0, -45), 0, orb_col)
			if last_hit_was_crit_or_skill:
				_spawn_floating_text(arena.enemy_pos + Vector2(-45, -112), "💥 魔力暴湧！共鳴 +%.0f%%" % res_gain, Color(0.75, 0.55, 1.0))

		if not GameManager.next_is_elite:
			if randf() < GameManager.get_effective_elite_spawn_chance():
				GameManager.next_is_elite = true

		if GameManager.next_is_elite:
			if GameManager.use_rune_resonance_system and rune_resonance_ui != null:
				rune_resonance_ui.spawn_soul_orb_from_global(arena.enemy_pos + Vector2(0, -45), 1, Color(1.0, 0.85, 0.25))
				var ch_pct := int(round(GameManager.get_effective_rush_chance() * 100.0))
				_spawn_floating_text(arena.enemy_pos + Vector2(-55, -138), "🔮 雙符文聽牌！菁英來襲 (覺醒率%d%%)" % ch_pct, Color(1.0, 0.82, 0.25))
				_append_log("🔮 [雙符文聽牌] 兩枚遠古符文同時點亮！下一隻【菁英怪】擊破後將衝擊第三符文（覺醒率 %d%%）！" % ch_pct)
			else:
				_spawn_floating_text(arena.enemy_pos + Vector2(-40, -115), "⚠️ 觸發菁英怪來襲！", Color(1.0, 0.35, 0.35))
				_append_log("⚠️ 殺氣凝聚！下一隻登場的將是強度 %.1f 倍的【菁英怪】！" % GameManager.elite_stat_multiplier)

	_spawn_enemy()
	_update_header_and_buttons()

func _spawn_item_drop_animation(item: EquipmentData, origin_pos: Vector2) -> void:
	var fx := DroppedItemFX.new(item)
	battle_viewport.add_child(fx)

	var ground_y := 235.0 - 28.0 + randf_range(-8.0, 15.0)
	var land_x := clampf(origin_pos.x + randf_range(-70.0, 60.0), 380.0, 660.0)
	var apex_y := origin_pos.y - randf_range(55.0, 85.0)
	var ground_wait := 0.35 + item.rarity * 0.08
	var target_fly_pos := Vector2(360.0 - 28.0, 310.0 + 35.0)

	fx.play_parabolic_drop(
		origin_pos,
		Vector2(land_x, ground_y),
		apex_y,
		target_fly_pos,
		ground_wait,
		0.0,
		false,
		func():
			var rarity_tag := "[%s] " % item.get_rarity_name()
			_spawn_floating_text(Vector2(land_x, ground_y - 25), "%s%s" % [rarity_tag, item.item_name], item.get_rarity_color()),
		func():
			GameManager.equipment_changed.emit()
			_spawn_floating_text(Vector2(320.0, 275.0), "+1 裝備已收入背包", Color(0.4, 1.0, 0.6))
	)

func _on_hero_defeated() -> void:
	is_reviving = true
	revive_timer = 0.0
	hero_hp = 0
	hero_atk_timer = 0.0
	hero_atk_bar.value = 0.0
	arena.is_reviving = true
	arena.revive_ratio = 0.0
	_spawn_floating_text(arena.hero_pos + Vector2(0, -85), "⏳ 復活詠唱中 (5.0s)...", Color(0.45, 0.85, 1.0))
	_append_log("💀 勇者倒下了！開始 5 秒「復活詠唱」，敵人暫停攻擊。")
	_update_combat_bars()

func _spawn_enemy() -> void:
	current_enemy_spawn_id += 1
	var k := GameManager.kill_count
	var m_cfg := GameManager.get_monster_config(k)
	var base_name: String = m_cfg.get("name", "史萊姆")

	enemy_is_elite = GameManager.next_is_elite or GameManager.is_boss_rush
	GameManager.next_is_elite = false
	GameManager.is_current_enemy_elite = enemy_is_elite

	arena.enemy_is_boss = enemy_is_elite
	arena.enemy_color = m_cfg.get("color", Color(0.35, 0.85, 0.45))
	arena.enemy_sprite_key = m_cfg.get("sprite_key", "")

	var base_hp := GameManager.get_normal_monster_max_hp(k)
	var base_atk := GameManager.get_normal_monster_atk(k)

	if enemy_is_elite:
		# 菁英怪：強度為當前擊殺基準的 N 倍 (GameManager.elite_stat_multiplier = 1.5)，攻速固定為 1.0
		var mult := GameManager.elite_stat_multiplier
		enemy_name = "【菁英】" + base_name
		enemy_max_hp = maxi(1, int(round(base_hp * mult)))
		enemy_hp = enemy_max_hp
		enemy_atk = maxi(1, int(round(base_atk * mult)))
		enemy_aspd = 1.0
	else:
		# 一般怪物：平滑降低成長曲線，讓玩家升級與換裝的速度能穩定壓制敵人
		enemy_name = base_name
		enemy_max_hp = base_hp
		enemy_hp = enemy_max_hp
		enemy_atk = base_atk
		enemy_aspd = 1.0

	# 敵方怪物基礎屬性初始值：連擊率 5%、直接傷害 0、迴避率 0%
	enemy_combo_rate = 0.05
	enemy_direct_dmg = 0
	enemy_dodge_rate = 0.0

	arena.enemy_title = enemy_name
	arena.queue_redraw()
	enemy_atk_timer = 0.0
	_update_combat_bars()

func _spawn_floating_text(pos: Vector2, text: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_font_size_override("font_size", 20)
	battle_viewport.add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", pos.y - 48.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)

func _on_stats_changed() -> void:
	hero_hp = mini(hero_hp, GameManager.get_total_max_hp())
	_update_header_and_buttons()

func _update_combat_bars() -> void:
	var max_hp := GameManager.get_total_max_hp()
	hero_hp_bar.max_value = max_hp
	if is_reviving:
		hero_hp_bar.value = int(round(max_hp * clampf(revive_timer / REVIVE_DURATION, 0.0, 1.0)))
		var remain := maxf(0.0, REVIVE_DURATION - revive_timer)
		hero_hp_label.text = "✨ 復活詠唱中... (%.1fs)" % remain
	else:
		hero_hp_bar.value = hero_hp
		hero_hp_label.text = "勇者 HP: %d / %d" % [hero_hp, max_hp]

	enemy_name_label.text = "%s (攻:%d | 連擊:%.0f%% | 直傷:%d | 迴避:%.0f%%)" % [
		enemy_name,
		enemy_atk,
		enemy_combo_rate * 100.0,
		enemy_direct_dmg,
		enemy_dodge_rate * 100.0
	]
	enemy_hp_bar.max_value = enemy_max_hp
	enemy_hp_bar.value = enemy_hp
	enemy_hp_label.text = "HP: %d / %d" % [enemy_hp, enemy_max_hp]

func _update_stage_label_text() -> void:
	if GameManager.is_boss_rush:
		stage_label.text = "🎰🔥【FEVER！BOSS RUSH ⚡2x極速】剩餘: %.1fs (討伐: %d隻) 🔥🎰" % [
			maxf(0.0, GameManager.boss_rush_timer),
			GameManager.boss_rush_kill_count
		]
		stage_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	else:
		stage_label.remove_theme_color_override("font_color")
		var elite_tag := ("   |   🔥 當前: 菁英怪 (%.1fx)" % GameManager.elite_stat_multiplier) if enemy_is_elite else (
			"   |   ⚠️ 下一隻: 菁英怪！" if GameManager.next_is_elite else ""
		)
		stage_label.text = "💀 累計討伐: %d 隻%s" % [GameManager.kill_count, elite_tag]

func _update_header_and_buttons() -> void:
	_update_stage_label_text()
	stats_label.text = "Lv.%d 勇者 | 💰 金幣: %d | 📘 技能點: %d | 💥 暴率: %.1f%% | 🔥 暴傷: %.2fx\n❤️ 生命: %d | ⚔️ 攻擊: %d | 🛡️ 防禦: %d | ⚡ 攻速: %.2f/秒 | 🔁 連擊: %.1f%% | 🗡️ 直傷: %d | 🍃 迴避: %.1f%%" % [
		GameManager.level,
		GameManager.gold,
		GameManager.skill_points,
		GameManager.get_total_crit_rate() * 100.0,
		GameManager.get_total_crit_dmg(),
		GameManager.get_total_max_hp(),
		GameManager.get_total_atk(),
		GameManager.get_total_def(),
		GameManager.get_total_aspd(),
		GameManager.get_total_combo_rate() * 100.0,
		GameManager.get_total_direct_dmg(),
		GameManager.get_total_dodge_rate() * 100.0
	]
	exp_bar.max_value = GameManager.get_max_exp()
	exp_bar.value = GameManager.current_exp
	_update_combat_bars()
	equipment_panel_ui.update_forge_and_upgrade_buttons()

func _refresh_all_ui() -> void:
	_update_header_and_buttons()
	equipment_panel_ui.refresh()
	skill_tree_panel_ui.refresh()

func _append_log(msg: String) -> void:
	debug_toolbar_ui.append_log(msg)
