class_name EquipmentPanelUI
extends RefCounted

signal floating_text_requested(pos: Vector2, text: String, col: Color)

var equip_list_vbox: VBoxContainer
var inv_list_vbox: VBoxContainer
var forge_btn: Button
var auto_equip_btn: Button
var auto_sell_btn: Button

# 紀錄各裝備槽的強化按鈕與圖示，供金幣變化時更新 disabled 狀態而不重建節點（保留懸浮 Tooltip）
var equipped_upg_btns: Dictionary = {}

func setup(
	p_equip_list_vbox: VBoxContainer,
	p_inv_list_vbox: VBoxContainer,
	p_forge_btn: Button,
	p_auto_equip_btn: Button,
	p_auto_sell_btn: Button
) -> void:
	equip_list_vbox = p_equip_list_vbox
	inv_list_vbox = p_inv_list_vbox
	forge_btn = p_forge_btn
	auto_equip_btn = p_auto_equip_btn
	auto_sell_btn = p_auto_sell_btn

	forge_btn.visible = true
	forge_btn.pressed.connect(func():
		if not GameManager.forge_random_equipment():
			floating_text_requested.emit(Vector2(360, 280), "金幣不足！", Color(1.0, 0.4, 0.4))
	)

	auto_equip_btn.pressed.connect(func():
		var count := GameManager.auto_equip_best()
		if count > 0:
			floating_text_requested.emit(Vector2(280, 260), "⚡ 已自動換上 %d 件最強裝備！" % count, Color(0.4, 1.0, 0.55))
	)

	auto_sell_btn.pressed.connect(func():
		var res := GameManager.auto_sell_weaker()
		var cnt: int = res.get("count", 0)
		var g: int = res.get("gold", 0)
		if cnt > 0:
			floating_text_requested.emit(Vector2(280, 260), "💰 售出 %d 件較弱裝備 (+%dG)" % [cnt, g], Color(1.0, 0.88, 0.3))
	)

func update_forge_and_upgrade_buttons() -> void:
	if forge_btn != null:
		forge_btn.text = "⚒️ 鍛造隨機裝備 (%d 金幣)" % GameManager.forge_cost()

	# 僅更新已存在的強化按鈕啟用狀態，不銷毀裝備圖示節點（避免戰鬥擊殺時 Tooltip 消失！）
	for slot_key in equipped_upg_btns.keys():
		var entry: Dictionary = equipped_upg_btns[slot_key]
		var btn: Button = entry.get("btn")
		if is_instance_valid(btn):
			var item: EquipmentData = GameManager.equipped.get(slot_key)
			if item != null:
				var cost := item.get_upgrade_cost()
				btn.text = "強化 (%dG)" % cost
				btn.disabled = GameManager.gold < cost
			else:
				btn.text = "無裝備"
				btn.disabled = true

func refresh() -> void:
	if equip_list_vbox == null or inv_list_vbox == null:
		return

	# 1. 三格視覺化穿戴裝備槽 (若已建立則原地更新，避免重建節點導致 Tooltip 關閉！)
	if equip_list_vbox.get_child_count() == 0:
		equipped_upg_btns.clear()
		var slots_hbox := HBoxContainer.new()
		slots_hbox.name = "SlotsHBox"
		slots_hbox.add_theme_constant_override("separation", 12)
		equip_list_vbox.add_child(slots_hbox)

		for slot_key in [EquipmentData.SlotType.WEAPON, EquipmentData.SlotType.ARMOR, EquipmentData.SlotType.SHIELD]:
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

			var margin := MarginContainer.new()
			margin.add_theme_constant_override("margin_left", 8)
			margin.add_theme_constant_override("margin_top", 8)
			margin.add_theme_constant_override("margin_right", 8)
			margin.add_theme_constant_override("margin_bottom", 8)
			card.add_child(margin)

			var vbox := VBoxContainer.new()
			vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.add_theme_constant_override("separation", 6)
			margin.add_child(vbox)

			var icon_center := CenterContainer.new()
			var icon := IconSlot.new(Vector2(64, 64))
			icon.name = "SlotIcon"
			icon_center.add_child(icon)
			vbox.add_child(icon_center)

			var upg_btn := Button.new()
			upg_btn.pressed.connect(func(): GameManager.upgrade_equipped(slot_key))
			equipped_upg_btns[slot_key] = { "btn": upg_btn, "icon": icon }
			vbox.add_child(upg_btn)
			slots_hbox.add_child(card)

	# 原地更新三格穿戴裝備的圖示與強化按鈕
	for slot_key in [EquipmentData.SlotType.WEAPON, EquipmentData.SlotType.ARMOR, EquipmentData.SlotType.SHIELD]:
		if equipped_upg_btns.has(slot_key):
			var entry: Dictionary = equipped_upg_btns[slot_key]
			var icon: IconSlot = entry["icon"]
			var upg_btn: Button = entry["btn"]
			var item: EquipmentData = GameManager.equipped.get(slot_key)
			icon.setup_equipment(item, slot_key, false)
			if item != null:
				var cost := item.get_upgrade_cost()
				upg_btn.text = "強化 (%dG)" % cost
				upg_btn.disabled = GameManager.gold < cost
			else:
				upg_btn.text = "無裝備"
				upg_btn.disabled = true

	# 更新自動穿最強 / 自動售出較弱按鈕狀態
	if auto_equip_btn != null:
		auto_equip_btn.disabled = not GameManager.has_stronger_in_inventory()
	if auto_sell_btn != null:
		var weak_cnt := GameManager.get_weaker_inventory_count()
		auto_sell_btn.disabled = (weak_cnt <= 0)
		auto_sell_btn.text = ("💰 售出較弱裝備 (%d)" % weak_cnt) if weak_cnt > 0 else "💰 售出較弱裝備"

	# 2. 備用背包視覺化欄位 (純 ICON 圖示網格：原地增減與更新，確保看 Tooltip 時即使打到新裝也不會跳掉！)
	if GameManager.inventory.is_empty():
		for c in inv_list_vbox.get_children():
			c.queue_free()
		var empty_box := HBoxContainer.new()
		empty_box.name = "EmptyBox"
		empty_box.add_theme_constant_override("separation", 10)
		for empty_idx in range(4):
			var empty_slot := IconSlot.new(Vector2(56, 56))
			empty_slot.setup_equipment(null, (empty_idx % 3) as EquipmentData.SlotType, false)
			empty_box.add_child(empty_slot)
		var empty_lbl := Label.new()
		empty_lbl.text = "背包目前空空如也\n打怪掉落或點擊上方「鍛造」即可獲得裝備！"
		empty_lbl.add_theme_color_override("font_color", Color(0.6, 0.62, 0.68))
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_box.add_child(empty_lbl)
		inv_list_vbox.add_child(empty_box)
	else:
		var grid: GridContainer = inv_list_vbox.get_node_or_null("InvGrid")
		if grid == null:
			for c in inv_list_vbox.get_children():
				c.queue_free()
			var hint_lbl := Label.new()
			hint_lbl.name = "HintLabel"
			hint_lbl.text = "💡 滑鼠移至圖示查看詳細素質  |  🖱️ 左鍵點擊：穿戴  |  🖱️ 右鍵點擊：出售  |  (▲較強 / ▼較弱)"
			hint_lbl.add_theme_font_size_override("font_size", 12)
			hint_lbl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
			inv_list_vbox.add_child(hint_lbl)

			grid = GridContainer.new()
			grid.name = "InvGrid"
			grid.columns = 9
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 10)
			inv_list_vbox.add_child(grid)

		# 補足或裁減圖示節點數量，保留既有節點以維持滑鼠懸浮 Tooltip 狀態
		var target_cnt := GameManager.inventory.size()
		while grid.get_child_count() > target_cnt:
			var last_child := grid.get_child(grid.get_child_count() - 1)
			grid.remove_child(last_child)
			last_child.queue_free()

		while grid.get_child_count() < target_cnt:
			var idx := grid.get_child_count()
			var icon := IconSlot.new(Vector2(62, 62))
			icon.left_clicked.connect(func():
				GameManager.equip_from_inventory(idx)
			)
			icon.right_clicked.connect(func():
				GameManager.sell_inventory_item(idx)
			)
			grid.add_child(icon)

		# 原地刷新每個背包格的裝備資料與 Tooltip
		for i in range(target_cnt):
			var icon_node: IconSlot = grid.get_child(i)
			var inv_item: EquipmentData = GameManager.inventory[i]
			icon_node.setup_equipment(inv_item, inv_item.slot, true)
