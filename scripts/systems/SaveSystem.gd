class_name SaveSystem
extends RefCounted

## 負責 JSON 存檔讀寫、刪除與 GameManager 狀態序列化

static func write_json(path: String, data: Dictionary) -> bool:
	var json_str := JSON.stringify(data, "\t")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("[Save] 無法寫入存檔檔案: ", path)
		return false
	file.store_string(json_str)
	file.close()
	return true

static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json_str := file.get_as_text()
	file.close()
	var parse_result = JSON.parse_string(json_str)
	if typeof(parse_result) != TYPE_DICTIONARY:
		return {}
	return parse_result as Dictionary

static func delete_save(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func save_game(gm: Node, path: String) -> bool:
	var save_dict := {
		"version": 1,
		"level": gm.level,
		"current_exp": gm.current_exp,
		"gold": gm.gold,
		"skill_points": gm.skill_points,
		"kill_count": gm.kill_count,
		"rune_resonance": gm.rune_resonance,
		"use_rune_resonance_system": gm.use_rune_resonance_system,
		"equipped": {},
		"inventory": [],
		"skills": []
	}

	for slot_key in gm.equipped.keys():
		var item: EquipmentData = gm.equipped[slot_key]
		save_dict["equipped"][str(slot_key)] = item.to_dict() if item != null else null

	for item: EquipmentData in gm.inventory:
		if item != null:
			save_dict["inventory"].append(item.to_dict())

	for s: SkillData in gm.skills:
		save_dict["skills"].append(s.to_dict())

	return write_json(path, save_dict)

static func load_game(gm: Node, path: String) -> bool:
	var d := read_json(path)
	if d.is_empty():
		return false

	gm.level = int(d.get("level", 1))
	gm.current_exp = int(d.get("current_exp", 0))
	gm.gold = int(d.get("gold", 50))
	gm.skill_points = int(d.get("skill_points", 0))
	gm.kill_count = int(d.get("kill_count", 0))
	gm.rune_resonance = clampf(float(d.get("rune_resonance", 0.0)), 0.0, 100.0)
	gm.use_rune_resonance_system = bool(d.get("use_rune_resonance_system", true))

	if d.has("equipped") and typeof(d["equipped"]) == TYPE_DICTIONARY:
		var eq_dict: Dictionary = d["equipped"]
		for slot_key_str in eq_dict.keys():
			var slot_key := int(slot_key_str) as EquipmentData.SlotType
			var item_data = eq_dict[slot_key_str]
			if typeof(item_data) == TYPE_DICTIONARY:
				gm.equipped[slot_key] = EquipmentData.from_dict(item_data)
			else:
				gm.equipped[slot_key] = null

	if d.has("inventory") and typeof(d["inventory"]) == TYPE_ARRAY:
		gm.inventory.clear()
		for item_dict in d["inventory"]:
			if typeof(item_dict) == TYPE_DICTIONARY:
				gm.inventory.append(EquipmentData.from_dict(item_dict))

	if d.has("skills") and typeof(d["skills"]) == TYPE_ARRAY:
		var skill_map: Dictionary = {}
		for sk_data in d["skills"]:
			if typeof(sk_data) == TYPE_DICTIONARY and sk_data.has("id"):
				skill_map[sk_data["id"]] = sk_data
		for s in gm.skills:
			if skill_map.has(s.id):
				s.apply_dict(skill_map[s.id])

	print("[Load] 成功讀取遊戲進度！Lv.", gm.level, " 金幣: ", gm.gold, " 累計擊殺: ", gm.kill_count)
	return true
