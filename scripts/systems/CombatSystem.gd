class_name CombatSystem
extends RefCounted

## 純戰鬥數值結算模組（無場景依賴，方便單元與 Headless 驗證）

static func resolve_hero_attack(
	hero_atk: int,
	dmg_multiplier: float,
	crit_rate: float,
	crit_dmg: float,
	direct_dmg: int,
	enemy_dodge_rate: float
) -> Dictionary:
	if randf() < enemy_dodge_rate:
		return {
			"dodged": true,
			"is_crit": false,
			"damage": 0
		}

	var is_crit := randf() < crit_rate
	var crit_mult := crit_dmg if is_crit else 1.0
	var raw_dmg := maxi(1, int(round(hero_atk * dmg_multiplier * crit_mult)))
	var final_dmg := raw_dmg + maxi(0, direct_dmg)
	return {
		"dodged": false,
		"is_crit": is_crit,
		"damage": final_dmg
	}

static func resolve_enemy_attack(
	enemy_atk: int,
	enemy_direct_dmg: int,
	hero_def: int,
	hero_dodge_rate: float,
	block_chance: float,
	block_reduction: float
) -> Dictionary:
	if randf() < hero_dodge_rate:
		return {
			"dodged": true,
			"is_blocked": false,
			"damage": 0
		}

	var mitigated_dmg := maxi(1, enemy_atk - hero_def)
	var is_blocked := randf() < block_chance
	if is_blocked:
		mitigated_dmg = maxi(1, int(round(mitigated_dmg * (1.0 - block_reduction))))

	var final_dmg := mitigated_dmg + maxi(0, enemy_direct_dmg)
	return {
		"dodged": false,
		"is_blocked": is_blocked,
		"damage": final_dmg
	}

static func calculate_defeat_rewards(kill_count: int, is_elite: bool, elite_stat_multiplier: float) -> Dictionary:
	var reward_mult := int(round(elite_stat_multiplier)) if is_elite else 1
	return {
		"gold": randi_range(10, 15) * reward_mult,
		"exp": (12 + kill_count * 3) * reward_mult,
		"drop_chance": 1.0 if is_elite else 0.05,
		"source_type": "elite" if is_elite else "normal"
	}
