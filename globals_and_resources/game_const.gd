extends Node
## All game data lives here: towers, enemies, levels, waves and upgrades.
##
## Adding content:
##   Tower:  add a TowerType, an entry in t_data, and its scene. The HUD and unlock menu pick it up.
##   Enemy:  add an EnemyType, an entry in e_data, and its scene. Basic enemies can use
##           slime_base.gd directly with `enemy_type` set in the inspector.
##   Level:  add an entry in level_data (scene, icon) and its waves in level_wave_data.
##           Clearing level N unlocks level N + 1.
##   Upgrade: add an Upgrade and an entry in upgrade_data. The upgrade menu picks it up.
##
## Physics layers: enemies and projectiles use layer 1, towers use layer 2.

enum EnemyType {
	GREEN_SLIME,
	BLUE_SLIME,
	TANK_SLIME,
	HEALER_SLIME,
	ICE_SLIME,
	BLACK_SLIME,
	SLIME_BOSS_ONE,
	SLIME_BOSS_TWO,
}

enum TowerType {
	NONE,
	ARCHER,
	FIREBALL,
	ZAP,
	BEAM,
	OVEN,
}

enum Upgrade {
	START_GOLD,
	WAVE_CLEAR_AWARD,
	ENEMY_KILL_AWARD_MULTIPLIER,
	CASTLE_HEALTH,
}

## Fraction of a tower's total cost refunded when it is sold.
const SELL_REFUND: float = 0.8

## Levels, in unlock order. Waves are in level_wave_data under the same key.
var level_data: Dictionary = {
	# light_scale: brightness of every glow (towers, fire, heals) on that map. Bright maps
	# like snow need less, or additive light washes them out.
	1: {
		"label": "Forest",
		"scene": "res://levels/level_1.tscn",
		"icon": "res://ui/icon_forest.PNG",
		"light_scale": 1.0,
	},
	2: {
		"label": "Snow",
		"scene": "res://levels/level_2.tscn",
		"icon": "res://ui/icon_snow.PNG",
		"light_scale": 0.45,
	},
}

## ---------------------------
## ---------- LOOKUPS ----------
## ---------------------------

func tower_stats(t_type: TowerType, lvl: int) -> Dictionary:
	return t_data[t_type]["lvl_data"][lvl]["stats"]

func tower_max_level(t_type: TowerType) -> int:
	return t_data[t_type]["lvl_data"].size()

## Total gold spent on a tower of this type and level (build cost plus upgrades).
func tower_total_cost(t_type: TowerType, lvl: int) -> int:
	var total: int = t_data[t_type]["cost"]
	for upgrade_lvl in range(2, lvl + 1):
		total += t_data[t_type]["lvl_data"][upgrade_lvl]["upgrade_cost"]
	return total

func tower_sell_value(t_type: TowerType, lvl: int) -> int:
	return int(tower_total_cost(t_type, lvl) * SELL_REFUND)

## Towers in display order (enum order), without NONE.
func tower_types() -> Array[TowerType]:
	var types: Array[TowerType] = []
	for t_type: TowerType in t_data:
		types.append(t_type)
	types.sort()
	return types

func upgrade_value(upgrade: Upgrade) -> Variant:
	return upgrade_data[upgrade]["lvl_data"][GameState.get_upgrade_level(upgrade)]["value"]

func upgrade_max_level(upgrade: Upgrade) -> int:
	return upgrade_data[upgrade]["lvl_data"].size()

func level_wave_count(level: int) -> int:
	return level_wave_data[level].size()

func _ready() -> void:
	_validate_data()

## Catch missing scenes or sprites at startup instead of mid-level.
func _validate_data() -> void:
	for e_type: EnemyType in e_data:
		var path: String = e_data[e_type].get("scene", "")
		if path == "":
			continue # Enemy without a scene yet (can't be used in waves).
		if not ResourceLoader.exists(path):
			push_error("Enemy %s: scene not found at %s" % [EnemyType.find_key(e_type), path])
	for t_type: TowerType in t_data:
		for key: String in ["scene", "sprite"]:
			if not ResourceLoader.exists(t_data[t_type][key]):
				push_error("Tower %s: %s not found at %s" % [TowerType.find_key(t_type), key, t_data[t_type][key]])
	for level: int in level_data:
		if not level_wave_data.has(level):
			push_error("Level %d has no waves in level_wave_data" % level)
		for wave: int in level_wave_data.get(level, {}):
			for phase: Dictionary in level_wave_data[level][wave]:
				if e_data[phase["enemy_type"]].get("scene", "") == "":
					push_error("Level %d wave %d uses %s, which has no scene" \
						% [level, wave, EnemyType.find_key(phase["enemy_type"])])

var upgrade_data: Dictionary = {
	Upgrade.START_GOLD: {
		"label": "Start Gold",
		"unit": " gold", # Shown after the value in the upgrade menu
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"value": 250,
			},
			2: {
				"upgrade_cost": 20,
				"value": 350,
			},
			3: {
				"upgrade_cost": 40,
				"value": 450,
			},
			4: {
				"upgrade_cost": 80,
				"value": 550,
			},
			5: {
				"upgrade_cost": 120,
				"value": 700,
			},
			6: {
				"upgrade_cost": 180,
				"value": 850,
			},
			7: {
				"upgrade_cost": 240,
				"value": 1000,
			},
			8: {
				"upgrade_cost": 320,
				"value": 1200,
			},
			9: {
				"upgrade_cost": 400,
				"value": 1400,
			},
			10: {
				"upgrade_cost": 500,
				"value": 1600,
			},
			11: {
				"upgrade_cost": 600,
				"value": 1900,
			},
			12: {
				"upgrade_cost": 720,
				"value": 2200,
			},
			13: {
				"upgrade_cost": 840,
				"value": 2500,
			},
			14: {
				"upgrade_cost": 980,
				"value": 2800,
			},
			15: {
				"upgrade_cost": 1120,
				"value": 3400,
			},
		}
	},
	Upgrade.WAVE_CLEAR_AWARD: {
		"label": "Wave Clear Award",
		"unit": " gold",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"value": 100,
			},
			2: {
				"upgrade_cost": 20,
				"value": 120,
			},
			3: {
				"upgrade_cost": 40,
				"value": 150,
			},
			4: {
				"upgrade_cost": 80,
				"value": 180,
			},
			5: {
				"upgrade_cost": 120,
				"value": 220,
			},
			6: {
				"upgrade_cost": 180,
				"value": 260,
			},
			7: {
				"upgrade_cost": 240,
				"value": 320,
			},
			8: {
				"upgrade_cost": 320,
				"value": 400,
			},
			9: {
				"upgrade_cost": 400,
				"value": 500,
			},
			10: {
				"upgrade_cost": 500,
				"value": 600,
			},
		}
	},
	Upgrade.ENEMY_KILL_AWARD_MULTIPLIER: {
		"label": "Enemy Kill Award",
		"unit": "x gold",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"value": 1.0,
			},
			2: {
				"upgrade_cost": 20,
				"value": 1.1,
			},
			3: {
				"upgrade_cost": 40,
				"value": 1.2,
			},
			4: {
				"upgrade_cost": 80,
				"value": 1.3,
			},
			5: {
				"upgrade_cost": 120,
				"value": 1.4,
			},
			6: {
				"upgrade_cost": 180,
				"value": 1.6,
			},
			7: {
				"upgrade_cost": 240,
				"value": 1.8,
			},
			8: {
				"upgrade_cost": 320,
				"value": 2.0,
			},
			9: {
				"upgrade_cost": 400,
				"value": 2.2,
			},
			10: {
				"upgrade_cost": 500,
				"value": 2.4,
			},
		}
	},
	Upgrade.CASTLE_HEALTH: {
		"label": "Tower Health",
		"unit": " HP",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"value": 20,
			},
			2: {
				"upgrade_cost": 20,
				"value": 30,
			},
			3: {
				"upgrade_cost": 40,
				"value": 40,
			},
			4: {
				"upgrade_cost": 80,
				"value": 50,
			},
			5: {
				"upgrade_cost": 120,
				"value": 60,
			},
			6: {
				"upgrade_cost": 180,
				"value": 80,
			},
			7: {
				"upgrade_cost": 240,
				"value": 100,
			},
			8: {
				"upgrade_cost": 320,
				"value": 120,
			},
			9: {
				"upgrade_cost": 400,
				"value": 150,
			},
			10: {
				"upgrade_cost": 500,
				"value": 180,
			},
		}
	}
}

## level -> wave -> list of phases. Each phase spawns `count` enemies, `wait_time` seconds apart.
var level_wave_data: Dictionary = {
	# Level
	1: {
		# Wave
		1: [
			# Phase
			{
				"enemy_type": EnemyType.GREEN_SLIME,
				"count": 5,
				"wait_time": 0.6
			},
		],
		2: [
			{
				"enemy_type": EnemyType.GREEN_SLIME,
				"count": 10,
				"wait_time": 0.6
			},
		],
		3: [
			{
				"enemy_type": EnemyType.GREEN_SLIME,
				"count": 5,
				"wait_time": 0.6
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 5,
				"wait_time": 0.6
			},
		],
		4: [
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 5,
				"wait_time": 0.6
			},
			{
				"enemy_type": EnemyType.GREEN_SLIME,
				"count": 5,
				"wait_time": 0.6
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 5,
				"wait_time": 0.6
			},
		],
		5: [
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 20,
				"wait_time": 0.6
			},
		],
		6: [
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 20,
				"wait_time": 0.4
			},
			{
				"enemy_type": EnemyType.GREEN_SLIME,
				"count": 20,
				"wait_time": 0.2
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 20,
				"wait_time": 0.4
			},
		],
		7: [
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 1,
				"wait_time": 2.0
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.15
			},
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 1,
				"wait_time": 2.0
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.15
			},
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 1,
				"wait_time": 2.0
			},
		],
		8: [
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 10,
				"wait_time": 0.3
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.2
			},
		],
		# Healers are spread out (~3.5s apart) so they can't heal each other.
		9: [
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.25},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.25},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.25},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.25},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.25},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.25},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.25},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 0.5},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 6, "wait_time": 0.25},
		],
		# Healers are spread out (~3.5s apart) so they can't heal each other.
		10: [
			{"enemy_type": EnemyType.TANK_SLIME, "count": 1, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 2, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 2, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 2, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 2, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 2, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 2, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 2, "wait_time": 1.0},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.5},
		],
		# Healers are spread out (3.5s+ apart) so they can't heal each other.
		11: [
			{"enemy_type": EnemyType.TANK_SLIME, "count": 4, "wait_time": 0.7},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 4, "wait_time": 0.7},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 4, "wait_time": 0.7},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 4, "wait_time": 0.7},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.TANK_SLIME, "count": 4, "wait_time": 0.7},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.2},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.2},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.2},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.2},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
			{"enemy_type": EnemyType.BLUE_SLIME, "count": 12, "wait_time": 0.2},
			{"enemy_type": EnemyType.HEALER_SLIME, "count": 1, "wait_time": 1.1},
		],
		12: [
			{
				"enemy_type": EnemyType.SLIME_BOSS_ONE,
				"count": 1,
				"wait_time": 1.0
			}
		]
	},
	2: {
		1: [
			# Phase
			{
				"enemy_type": EnemyType.ICE_SLIME,
				"count": 5,
				"wait_time": 1.0
			},
		],
		2: [
			{
				"enemy_type": EnemyType.ICE_SLIME,
				"count": 10,
				"wait_time": 0.6
			},
		],
		# A gentler preview of wave 4's black slime swarm.
		3: [
			{
				"enemy_type": EnemyType.BLACK_SLIME,
				"count": 20,
				"wait_time": 0.4
			},
		],
		4: [
			{
				"enemy_type": EnemyType.BLACK_SLIME,
				"count": 50,
				"wait_time": 0.08
			},
		],
		5: [
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 10,
				"wait_time": 0.6
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 5,
				"wait_time": 0.4
			},
			{
				"enemy_type": EnemyType.BLACK_SLIME,
				"count": 25,
				"wait_time": 0.1
			},
		],
		6: [
			{
				"enemy_type": EnemyType.ICE_SLIME,
				"count": 40,
				"wait_time": 0.3
			},
		],
		7: [
			{
				"enemy_type": EnemyType.ICE_SLIME,
				"count": 15,
				"wait_time": 0.3
			},
			{
				"enemy_type": EnemyType.BLACK_SLIME,
				"count": 80,
				"wait_time": 0.1
			},
		],
		8: [
			{
				"enemy_type": EnemyType.ICE_SLIME,
				"count": 30,
				"wait_time": 0.3
			},
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 50,
				"wait_time": 0.3
			},
		],
		9: [
			{
				"enemy_type": EnemyType.ICE_SLIME,
				"count": 30,
				"wait_time": 0.2
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 8,
				"wait_time": 0.2
			},
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 30,
				"wait_time": 0.2
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 8,
				"wait_time": 0.2
			},
			{
				"enemy_type": EnemyType.BLACK_SLIME,
				"count": 50,
				"wait_time": 0.05
			},
		],
		10: [
			{
				"enemy_type": EnemyType.SLIME_BOSS_ONE,
				"count": 5,
				"wait_time": 3.0
			},
		],
	}
}

## Enemy Data
var e_data: Dictionary = {
	EnemyType.GREEN_SLIME: {
		"hp": 1,
		"speed": 40,
		"tower_damage": 1,
		"label": "Green Slime",
		"scene": "res://entities/enemies/scenes/slime_green.tscn",
		"gold_award": 5,
		"rp_award": 1,
	},
	EnemyType.BLUE_SLIME: {
		"hp": 3,
		"speed": 50,
		"tower_damage": 2,
		"label": "Blue Slime",
		"scene": "res://entities/enemies/scenes/slime_blue.tscn",
		"gold_award": 10,
		"rp_award": 2,
	},
	EnemyType.TANK_SLIME: {
		"hp": 20,
		"speed": 35,
		"tower_damage": 5,
		"label": "Tank Slime",
		"scene": "res://entities/enemies/scenes/slime_tank.tscn",
		"gold_award": 15,
		"rp_award": 5,
	},
	EnemyType.HEALER_SLIME: {
		"hp": 7,
		"speed": 35,
		"tower_damage": 1,
		"label": "Healer Slime",
		"scene": "res://entities/enemies/scenes/slime_healer.tscn",
		"gold_award": 20,
		"rp_award": 30,
	},
	EnemyType.ICE_SLIME: {
		"hp": 8,
		"speed": 40,
		"tower_damage": 5,
		"label": "Ice Slime",
		"scene": "res://entities/enemies/scenes/slime_ice.tscn",
		"gold_award": 25,
		"rp_award": 20,
	},
	EnemyType.BLACK_SLIME: {
		"hp": 5,
		"speed": 60,
		"tower_damage": 3,
		"label": "Black Slime",
		"scene": "res://entities/enemies/scenes/slime_black.tscn",
		"gold_award": 10,
		"rp_award": 5,
	},
	EnemyType.SLIME_BOSS_ONE: {
		"hp": 600,
		"speed": 20,
		"tower_damage": 100000,
		"label": "Gelatinous Terror",
		"scene": "res://entities/enemies/scenes/slime_boss_1.tscn",
		"gold_award": 500,
		"rp_award": 500,
	},
	EnemyType.SLIME_BOSS_TWO: {
		"hp": 2000,
		"speed": 30,
		"tower_damage": 100000,
		"label": "Frozen Monstrosity",
		"scene": "", # TODO: no scene yet
		"gold_award": 2000,
		"rp_award": 1500,
	},
}

## Tower Data
var t_data: Dictionary = {
	TowerType.ARCHER: {
		"scene": "res://entities/towers/scenes/tower_archer.tscn",
		"sprite": "res://entities/towers/tower_archer.png",
		"hotkey": KEY_A,
		"description": "Shoots arrows at the closest slime. Upgrades add range, pierce and attack speed.",
		"cost": 200,
		"unlock_rp_cost": 0,
		"label": "Archer Tower",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"damage": 1,
					"atk_range": 80,
					"atk_cooldown": 1.4,
					"pierce": 1,
				},
			},
			2: {
				"upgrade_cost": 100,
				"upgrade_desc": "Attack range +40%",
				"stats": {
					"damage": 1,
					"atk_range": 112,
					"atk_cooldown": 1.4,
					"pierce": 1,
				},
			},
			3: {
				"upgrade_cost": 150,
				"upgrade_desc": "Arrow pierce +1",
				"stats": {
					"damage": 1,
					"atk_range": 120,
					"atk_cooldown": 1.4,
					"pierce": 2,
				},
			},
			4: {
				"upgrade_cost": 250,
				"upgrade_desc": "Attack delay -50%",
				"stats": {
					"damage": 1,
					"atk_range": 120,
					"atk_cooldown": 0.7,
					"pierce": 2,
				},
			},
		},
	},
	TowerType.FIREBALL: {
		"scene": "res://entities/towers/scenes/tower_fireball.tscn",
		"sprite": "res://entities/towers/tower_fireball.png",
		"hotkey": KEY_F,
		"description": "Shoots fireballs that deal AOE damage. Strong against dense groups of slimes.",
		"cost": 500,
		"unlock_rp_cost": 200,
		"label": "Fireball Tower",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"damage": 1,
					"atk_range": 60,
					"atk_cooldown": 2.5,
				},
			},
			2: {
				"upgrade_cost": 400,
				"upgrade_desc": "Damage +1",
				"stats": {
					"damage": 2,
					"atk_range": 60,
					"atk_cooldown": 2.5,
				},
			},
			3: {
				"upgrade_cost": 600,
				"upgrade_desc": "Attack delay -40%",
				"stats": {
					"damage": 2,
					"atk_range": 60,
					"atk_cooldown": 1.5,
				},
			},
		},
	},
	TowerType.ZAP: {
		"scene": "res://entities/towers/scenes/tower_zap.tscn",
		"sprite": "res://entities/towers/tower_zap.png",
		"hotkey": KEY_Z,
		"description": "Zaps enemies, pausing their movement and ability cooldowns for a short time.",
		"cost": 350,
		"unlock_rp_cost": 500,
		"label": "Zap Tower",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"damage": 1,
					"atk_range": 70,
					"atk_cooldown": 3.6,
					"zap_count": 3,
				},
			},
			2: {
				"upgrade_cost": 250,
				"upgrade_desc": "+2 zap chain",
				"stats": {
					"damage": 1,
					"atk_range": 70,
					"atk_cooldown": 3.6,
					"zap_count": 5,
				},
			},
			3: {
				"upgrade_cost": 450,
				"upgrade_desc": "Attack delay -40%",
				"stats": {
					"damage": 1,
					"atk_range": 70,
					"atk_cooldown": 2.2,
					"zap_count": 5,
				},
			},
		},
	},
	TowerType.BEAM: {
		"scene": "res://entities/towers/scenes/tower_beam.tscn",
		"sprite": "res://entities/towers/tower_beam.png",
		"hotkey": KEY_B,
		"description": "Deals rapid damage to a single target. Can instantly switch targets.",
		"cost": 1100,
		"unlock_rp_cost": 1000,
		"label": "Beam Tower",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"damage": 1,
					"atk_range": 70,
					"atk_cooldown": 0.3,
				},
			},
			2: {
				"upgrade_cost": 650,
				"upgrade_desc": "Attack delay -33%",
				"stats": {
					"damage": 1,
					"atk_range": 70,
					"atk_cooldown": 0.2,
				},
			},
			3: {
				"upgrade_cost": 1200,
				"upgrade_desc": "Damage +1",
				"stats": {
					"damage": 2,
					"atk_range": 70,
					"atk_cooldown": 0.2,
				},
			},
		},
	},
	TowerType.OVEN: {
		"scene": "res://entities/towers/scenes/tower_oven.tscn",
		"sprite": "res://entities/towers/tower_oven.png",
		"hotkey": KEY_O,
		"description": "Disperses heat waves that speed up nearby towers by 50% for a brief time. Removes frost.",
		"cost": 300,
		"unlock_rp_cost": 600,
		"label": "Oven",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"atk_range": 40,
					"atk_cooldown": 4.0,
					"boost_length": 1.5,
				},
			},
			2: {
				"upgrade_cost": 150,
				"upgrade_desc": "Heat wave delay -25%",
				"stats": {
					"atk_range": 40,
					"atk_cooldown": 3.0,
					"boost_length": 1.5,
				},
			},
			3: {
				"upgrade_cost": 400,
				"upgrade_desc": "Heat wave radius +50%",
				"stats": {
					"atk_range": 60,
					"atk_cooldown": 3.0,
					"boost_length": 1.5,
				},
			},
		},
	},
}

