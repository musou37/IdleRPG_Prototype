extends SceneTree

var _failures: Array[String] = []
var _checks: int = 0

func _initialize() -> void:
	print("=== [Verify] IdleRPG_Prototype Headless Check ===")
	_check_all_scripts("res://scripts")
	_check_main_scene()
	_check_required_assets()
	_check_equipment_and_skill_data()
	_check_combat_system()
	_check_save_system_roundtrip()

	print("=== [Verify] Completed %d checks, %d failures ===" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("[Verify] PASS")
		quit(0)
	else:
		for f in _failures:
			push_error("[Verify] FAIL: " + f)
		quit(1)

func _assert_true(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)

func _check_all_scripts(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		_failures.append("Cannot open directory: " + dir_path)
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if dir.current_is_dir():
				_check_all_scripts(full)
			elif name.ends_with(".gd"):
				var res := load(full)
				_assert_true(res != null and res is GDScript and res.can_instantiate(), "Failed to compile/load script: " + full)
		name = dir.get_next()
	dir.list_dir_end()

func _check_main_scene() -> void:
	var packed := load("res://scenes/Main.tscn")
	_assert_true(packed != null and packed is PackedScene, "Failed to load res://scenes/Main.tscn")

func _check_required_assets() -> void:
	var required_paths: Array[String] = [
		AssetLoader.PATH_CUTIN_HERO,
		AssetLoader.PATH_BG_NORMAL,
		AssetLoader.PATH_BG_BOSS_RUSH,
		AssetLoader.PATH_SPRITE_HERO,
		AssetLoader.PATH_SPRITE_HERO_ATTACK,
		AssetLoader.PATH_SPRITE_MONSTER_NORMAL,
		AssetLoader.PATH_SPRITE_MONSTER_NORMAL_ATTACK,
		AssetLoader.PATH_SPRITE_MONSTER_BOSS,
		AssetLoader.PATH_SPRITE_MONSTER_BOSS_ATTACK,
		AssetLoader.PATH_CHEST_ORNATE,
		AssetLoader.PATH_CHEST_LUXURY,
		AssetLoader.PATH_CHEST_ULTIMATE,
		AssetLoader.PATH_CHEST_ORNATE_CLOSED,
		AssetLoader.PATH_CHEST_LUXURY_CLOSED,
		AssetLoader.PATH_CHEST_ULTIMATE_CLOSED,
		AssetLoader.PATH_ICON_WEAPON,
		AssetLoader.PATH_ICON_ARMOR,
		AssetLoader.PATH_ICON_SHIELD
	]
	for p in required_paths:
		_assert_true(FileAccess.file_exists(ProjectSettings.globalize_path(p)), "Missing required asset: " + p)

func _check_equipment_and_skill_data() -> void:
	var eq := EquipmentData.new()
	eq.id = "test_sword"
	eq.item_name = "測試劍"
	eq.slot = EquipmentData.SlotType.WEAPON
	eq.rarity = EquipmentData.Rarity.ORANGE
	eq.level = 3
	eq.base_atk = 10
	eq.roll_sub_stats(2, 1.0)
	_assert_true(eq.sub_stats.size() == 4, "Orange equipment should roll 4 sub_stats, got %d" % eq.sub_stats.size())
	_assert_true(eq.get_main_atk() > 0, "Equipment main atk should be > 0")
	var restored := EquipmentData.from_dict(eq.to_dict())
	_assert_true(restored.item_name == eq.item_name and restored.sub_stats.size() == 4, "EquipmentData dict roundtrip failed")

	var sk := SkillData.new()
	sk.id = "reckless"
	sk.level = 2
	sk.points_spent = 1
	var sk_dict := sk.to_dict()
	var sk2 := SkillData.new()
	sk2.apply_dict(sk_dict)
	_assert_true(sk2.level == 2 and sk2.points_spent == 1, "SkillData dict roundtrip failed")

func _check_combat_system() -> void:
	# 必定閃避測試
	var dodge_res := CombatSystem.resolve_hero_attack(100, 1.0, 0.0, 1.5, 10, 1.0)
	_assert_true(dodge_res["dodged"] == true and dodge_res["damage"] == 0, "100% enemy dodge should deal 0 damage")

	# 必定暴擊 + 直傷測試 (100 * 1.0 * 2.0 + 15 = 215)
	var crit_res := CombatSystem.resolve_hero_attack(100, 1.0, 1.0, 2.0, 15, 0.0)
	_assert_true(crit_res["is_crit"] == true and crit_res["damage"] == 215, "Hero crit+direct_dmg calculation mismatch: %s" % str(crit_res))

	# 敵方攻擊 + 格檔 + 直傷測試 (max(1, 50 - 10)=40 -> *0.7 = 28 -> +5 = 33)
	var enemy_res := CombatSystem.resolve_enemy_attack(50, 5, 10, 0.0, 1.0, 0.30)
	_assert_true(enemy_res["is_blocked"] == true and enemy_res["damage"] == 33, "Enemy block+direct_dmg calculation mismatch: %s" % str(enemy_res))

func _check_save_system_roundtrip() -> void:
	var test_path := "user://idle_rpg_verify_tmp.json"
	var sample := {
		"version": 1,
		"level": 5,
		"gold": 321,
		"kill_count": 12
	}
	_assert_true(SaveSystem.write_json(test_path, sample), "SaveSystem.write_json failed")
	var loaded := SaveSystem.read_json(test_path)
	_assert_true(int(loaded.get("level", 0)) == 5 and int(loaded.get("gold", 0)) == 321, "SaveSystem.read_json mismatch")
	SaveSystem.delete_save(test_path)
	_assert_true(not FileAccess.file_exists(test_path), "SaveSystem.delete_save failed")
