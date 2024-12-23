extends Node

## Physics layers
# Enemies: 1
# Projectiles: 1
# Towers: 2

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
}

var enemy_scene_dirs: Dictionary = {
	EnemyType.GREEN_SLIME: "res://entities/enemies/scenes/slime_green.tscn",
	EnemyType.BLUE_SLIME: "res://entities/enemies/scenes/slime_blue.tscn",
	EnemyType.TANK_SLIME: "res://entities/enemies/scenes/slime_tank.tscn",
	EnemyType.HEALER_SLIME: "res://entities/enemies/scenes/slime_healer.tscn",
	EnemyType.ICE_SLIME: "res://entities/enemies/scenes/slime_ice.tscn",
	EnemyType.BLACK_SLIME: "res://entities/enemies/scenes/slime_black.tscn",
	EnemyType.SLIME_BOSS_ONE: "res://entities/enemies/scenes/slime_boss_1.tscn",
	EnemyType.SLIME_BOSS_TWO: "res://entities/enemies/scenes/slime_boss_2.tscn",
}

var tower_sprite_dirs: Dictionary = {
	TowerType.ARCHER: "res://entities/towers/tower_archer.png",
	TowerType.FIREBALL: "res://entities/towers/tower_fireball.png",
	TowerType.ZAP: "res://entities/towers/tower_zap.png",
	TowerType.BEAM: "res://entities/towers/tower_beam.png",
	TowerType.OVEN: "res://entities/towers/tower_oven.png",
}

var tower_scene_dirs: Dictionary = {
	TowerType.ARCHER: "res://entities/towers/scenes/tower_archer.tscn",
	TowerType.FIREBALL: "res://entities/towers/scenes/tower_fireball.tscn",
	TowerType.ZAP: "res://entities/towers/scenes/tower_zap.tscn",
	TowerType.BEAM: "res://entities/towers/scenes/tower_beam.tscn",
	TowerType.OVEN: "res://entities/towers/scenes/tower_oven.tscn",
}

var upgrade_data: Dictionary = {
	Upgrade.START_GOLD: {
		"label": "Start Gold",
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
				"upgrade_cost": 60,
				"value": 550,
			},
			5: {
				"upgrade_cost": 100,
				"value": 700,
			},
			6: {
				"upgrade_cost": 140,
				"value": 850,
			},
			7: {
				"upgrade_cost": 180,
				"value": 1000,
			},
			8: {
				"upgrade_cost": 250,
				"value": 1200,
			},
			9: {
				"upgrade_cost": 320,
				"value": 1400,
			},
			10: {
				"upgrade_cost": 400,
				"value": 1600,
			},
			11: {
				"upgrade_cost": 500,
				"value": 1900,
			},
			12: {
				"upgrade_cost": 600,
				"value": 2200,
			},
			13: {
				"upgrade_cost": 700,
				"value": 2500,
			},
			14: {
				"upgrade_cost": 800,
				"value": 2800,
			},
			15: {
				"upgrade_cost": 1000,
				"value": 3400,
			},
		}
	},
	Upgrade.WAVE_CLEAR_AWARD: {
		"label": "Wave Clear Award",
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
				"upgrade_cost": 60,
				"value": 180,
			},
			5: {
				"upgrade_cost": 100,
				"value": 220,
			},
			6: {
				"upgrade_cost": 140,
				"value": 260,
			},
			7: {
				"upgrade_cost": 220,
				"value": 320,
			},
			8: {
				"upgrade_cost": 340,
				"value": 400,
			},
			9: {
				"upgrade_cost": 520,
				"value": 500,
			},
			10: {
				"upgrade_cost": 700,
				"value": 600,
			},
		}
	},
	Upgrade.ENEMY_KILL_AWARD_MULTIPLIER: {
		"label": "Enemy Kill Award",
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
				"upgrade_cost": 50,
				"value": 1.2,
			},
			4: {
				"upgrade_cost": 100,
				"value": 1.3,
			},
			5: {
				"upgrade_cost": 150,
				"value": 1.4,
			},
			6: {
				"upgrade_cost": 250,
				"value": 1.6,
			},
			7: {
				"upgrade_cost": 400,
				"value": 1.8,
			},
			8: {
				"upgrade_cost": 600,
				"value": 2.0,
			},
			9: {
				"upgrade_cost": 1000,
				"value": 2.4,
			},
			10: {
				"upgrade_cost": 1500,
				"value": 2.8,
			},
		}
	}
}

# TODO: make this const?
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
		#1: [
			## Phase
			#{
				#"enemy_type": EnemyType.TANK_SLIME,
				#"count": 5,
				#"wait_time": 1
			#},
			#{
				#"enemy_type": EnemyType.HEALER_SLIME,
				#"count": 5,
				#"wait_time": 1
			#},
		#],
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
		9: [
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.3
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 3,
				"wait_time": 0.3
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.3
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 3,
				"wait_time": 0.3
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.3
			},
		],
		10: [
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 5,
				"wait_time": 1.2
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 3,
				"wait_time": 1.0
			},
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 5,
				"wait_time": 1.2
			},
		],
		11: [
			{
				"enemy_type": EnemyType.TANK_SLIME,
				"count": 20,
				"wait_time": 0.8
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 3,
				"wait_time": 0.4
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.2
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 3,
				"wait_time": 0.4
			},
			{
				"enemy_type": EnemyType.BLUE_SLIME,
				"count": 30,
				"wait_time": 0.2
			},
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
				"count": 5,
				"wait_time": 0.6
			},
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 4,
				"wait_time": 0.6
			},
			{
				"enemy_type": EnemyType.ICE_SLIME,
				"count": 5,
				"wait_time": 0.6
			},
		],
		3: [
			{
				"enemy_type": EnemyType.HEALER_SLIME,
				"count": 10,
				"wait_time": 0.5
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
				"enemy_type": EnemyType.SLIME_BOSS_ONE,
				"count": 60,
				"wait_time": 3.0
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
	}
}

## Enemy Data
var e_data: Dictionary = {
	EnemyType.GREEN_SLIME: {
		"hp": 1,
		"speed": 40,
		"tower_damage": 1,
		"label": "Green Slime",
		"gold_award": 5,
		"rp_award": 1,
	},
	EnemyType.BLUE_SLIME: {
		"hp": 3,
		"speed": 50,
		"tower_damage": 2,
		"label": "Blue Slime",
		"gold_award": 10,
		"rp_award": 2,
	},
	EnemyType.TANK_SLIME: {
		"hp": 15,
		"speed": 35,
		"tower_damage": 5,
		"label": "Tank Slime",
		"gold_award": 15,
		"rp_award": 5,
	},
	EnemyType.HEALER_SLIME: {
		"hp": 6,
		"speed": 35,
		"tower_damage": 1,
		"label": "Healer Slime",
		"gold_award": 20,
		"rp_award": 30,
	},
	EnemyType.ICE_SLIME: {
		"hp": 8,
		"speed": 40,
		"tower_damage": 5,
		"label": "Ice Slime",
		"gold_award": 25,
		"rp_award": 20,
	},
	EnemyType.BLACK_SLIME: {
		"hp": 5,
		"speed": 60,
		"tower_damage": 3,
		"label": "Black Slime",
		"gold_award": 10,
		"rp_award": 5,
	},
	EnemyType.SLIME_BOSS_ONE: {
		"hp": 500,
		"speed": 20,
		"tower_damage": 100000,
		"label": "Gelatinous Terror",
		"gold_award": 500,
		"rp_award": 200,
	},
	EnemyType.SLIME_BOSS_TWO: {
		"hp": 2000,
		"speed": 30,
		"tower_damage": 100000,
		"label": "Frozen Monstrosity",
		"gold_award": 2000,
		"rp_award": 1500,
	},
}

## Tower Data
var t_data: Dictionary = {
	TowerType.ARCHER: {
		"cost": 200,
		"label": "Archer Tower",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"damage": 1,
					"atk_range": 90,
					"atk_cooldown": 1.4,
					"pierce": 1,
				},
			},
			2: {
				"upgrade_cost": 100,
				"upgrade_desc": "Attack range +33%",
				"stats": {
					"damage": 1,
					"atk_range": 120,
					"atk_cooldown": 1.4,
					"pierce": 1,
				},
			},
			3: {
				"upgrade_cost": 200,
				"upgrade_desc": "Arrow pierce +1",
				"stats": {
					"damage": 1,
					"atk_range": 120,
					"atk_cooldown": 1.4,
					"pierce": 2,
				},
			},
			4: {
				"upgrade_cost": 350,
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
		"cost": 500,
		"label": "Fireball Tower",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"damage": 1,
					"atk_range": 60,
					#"atk_cooldown": 2.7,
					"atk_cooldown": 2.5,
				},
			},
			2: {
				"upgrade_cost": 400,
				"upgrade_desc": "Damage +1",
				"stats": {
					"damage": 2,
					"atk_range": 60,
					#"atk_cooldown": 2.7,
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
		"cost": 350,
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
		"cost": 1100,
		"label": "Beam Tower",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					"damage": 1,
					"atk_range": 80,
					"atk_cooldown": 0.3,
				},
			},
			2: {
				"upgrade_cost": 650,
				"upgrade_desc": "Attack delay -33%",
				"stats": {
					"damage": 1,
					"atk_range": 80,
					"atk_cooldown": 0.2,
				},
			},
			3: {
				"upgrade_cost": 1200,
				"upgrade_desc": "Damage +1",
				"stats": {
					"damage": 2,
					"atk_range": 80,
					"atk_cooldown": 0.2,
				},
			},
		},
	},
	TowerType.OVEN: {
		"cost": 300,
		"label": "Oven",
		"lvl_data": {
			1: {
				"upgrade_cost": 0,
				"upgrade_desc": "Base stats",
				"stats": {
					#"damage": 1,
					"atk_range": 40,
					"atk_cooldown": 4.0,
					"boost_length": 1.0,
				},
			},
			2: {
				"upgrade_cost": 150,
				"upgrade_desc": "Heat wave delay -25%",
				"stats": {
					#"damage": 1,
					"atk_range": 40,
					"atk_cooldown": 3.0,
					"boost_length": 1.0,
				},
			},
			3: {
				"upgrade_cost": 400,
				"upgrade_desc": "Heat wave radius +50%",
				"stats": {
					#"damage": 2,
					"atk_range": 60,
					"atk_cooldown": 3.0,
					"boost_length": 1.0,
				},
			},
		},
	},
}

#const wave_award = 100
