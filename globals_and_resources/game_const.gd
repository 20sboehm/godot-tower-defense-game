extends Node
## Game data: towers, enemies and levels are Resources in data/; permanent upgrades are below.
##
## Adding content:
##   Tower:  add a TowerType, a TowerDef .tres in data/towers/, and the tower's scene.
##           The HUD and the unlock menu pick it up.
##   Enemy:  add an EnemyType, an EnemyDef .tres in data/enemies/, and its scene. Basic enemies
##           can use slime_base.gd directly with `enemy_type` set in the inspector.
##   Level:  add a LevelDef .tres in data/levels/ (scene, icon, waves) with the next number.
##           Clearing level N unlocks level N + 1.
##   Upgrade: add an Upgrade and an entry in upgrade_data. The upgrade menu picks it up.
##
## The .tres files store enum values as numbers, so only ever add new enum values at the end.
## Every file in data/ is checked at startup; problems show up as errors in the Output panel.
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

const TOWER_DIR: String = "res://data/towers"
const ENEMY_DIR: String = "res://data/enemies"
const LEVEL_DIR: String = "res://data/levels"

## Fraction of a tower's total cost refunded when it is sold.
const SELL_REFUND: float = 0.8

var _towers: Dictionary[TowerType, TowerDef] = {}
var _enemies: Dictionary[EnemyType, EnemyDef] = {}
var _levels: Array[LevelDef] = [] # Level 1 first

## Loaded here rather than in _ready so other autoloads can use the data in their own _ready.
func _init() -> void:
	for res: Resource in _load_dir(TOWER_DIR):
		var def: TowerDef = res as TowerDef
		if not _check(def != null, "%s is not a TowerDef" % res.resource_path):
			continue
		if _check(def.type not in _towers, "Two towers have type %s" % TowerType.find_key(def.type)):
			_towers[def.type] = def
	for res: Resource in _load_dir(ENEMY_DIR):
		var def: EnemyDef = res as EnemyDef
		if not _check(def != null, "%s is not an EnemyDef" % res.resource_path):
			continue
		if _check(def.type not in _enemies, "Two enemies have type %s" % EnemyType.find_key(def.type)):
			_enemies[def.type] = def
	for res: Resource in _load_dir(LEVEL_DIR):
		var def: LevelDef = res as LevelDef
		if _check(def != null, "%s is not a LevelDef" % res.resource_path):
			_levels.append(def)
	_levels.sort_custom(func(a: LevelDef, b: LevelDef) -> bool: return a.number < b.number)
	_validate_data()

func _load_dir(dir: String) -> Array[Resource]:
	var resources: Array[Resource] = []
	for file: String in ResourceLoader.list_directory(dir):
		if file.get_extension() in ["tres", "res"]:
			resources.append(load(dir.path_join(file)))
	return resources

## ---------------------------
## ---------- LOOKUPS ----------
## ---------------------------

func tower(t_type: TowerType) -> TowerDef:
	return _towers[t_type]

func enemy(e_type: EnemyType) -> EnemyDef:
	return _enemies[e_type]

## Levels are numbered from 1.
func level(number: int) -> LevelDef:
	return _levels[number - 1]

func level_count() -> int:
	return _levels.size()

## Towers in display order (enum order), without NONE.
func tower_types() -> Array[TowerType]:
	var types: Array[TowerType] = []
	types.assign(_towers.keys())
	types.sort()
	return types

## Enemies in enum order, including ones without a scene yet.
func enemy_types() -> Array[EnemyType]:
	var types: Array[EnemyType] = []
	types.assign(_enemies.keys())
	types.sort()
	return types

func tower_sell_value(t_type: TowerType, lvl: int, path: int) -> int:
	return int(tower(t_type).total_cost(lvl, path) * SELL_REFUND)

func upgrade_value(upgrade: Upgrade) -> Variant:
	return upgrade_data[upgrade]["lvl_data"][GameState.get_upgrade_level(upgrade)]["value"]

func upgrade_max_level(upgrade: Upgrade) -> int:
	return upgrade_data[upgrade]["lvl_data"].size()

## ---------------------------
## ---------- CHECKS ----------
## ---------------------------

## Pushes an error if `condition` is false. Returns `condition`.
func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error("Game data: " + message)
	return condition

## Catches missing or broken data at startup instead of mid-level.
func _validate_data() -> void:
	for t_type: TowerType in TowerType.values():
		if t_type != TowerType.NONE:
			_check(t_type in _towers, "No TowerDef in %s for %s" % [TOWER_DIR, TowerType.find_key(t_type)])
	for e_type: EnemyType in EnemyType.values():
		_check(e_type in _enemies, "No EnemyDef in %s for %s" % [ENEMY_DIR, EnemyType.find_key(e_type)])

	for def: TowerDef in _towers.values():
		var path: String = def.resource_path
		_check(def.scene != null and def.sprite != null, "%s needs a scene and a sprite" % path)
		_check(def.max_level() > 0, "%s has no levels" % path)
		for i in def.levels.size():
			_check(def.levels[i] != null and not def.levels[i].stats.is_empty(), "%s level %d has no stats" % [path, i + 1])
		if not def.has_paths():
			continue
		if not _check(def.paths.size() == 2 and def.paths[0] != null and def.paths[1] != null,
				"%s needs exactly two paths (or none)" % path):
			continue
		var a: TowerPath = def.paths[0]
		var b: TowerPath = def.paths[1]
		_check(a.levels.size() > 0 and a.levels.size() == b.levels.size(),
			"%s: both paths need the same number of levels" % path)
		for i in mini(a.levels.size(), b.levels.size()):
			_check(a.levels[i].upgrade_cost == b.levels[i].upgrade_cost,
				"%s: both paths must cost the same at level %d" % [path, def.levels.size() + i + 1])
			for p: TowerPath in [a, b]:
				_check(not p.levels[i].stats.is_empty(), "%s path %s level %d has no stats" % [path, p.name, i + 1])

	for i in _levels.size():
		var def: LevelDef = _levels[i]
		var path: String = def.resource_path
		_check(def.number == i + 1, "Levels must be numbered 1, 2, 3... with no gaps (%s is %d)" % [path, def.number])
		_check(ResourceLoader.exists(def.scene), "%s: scene not found at %s" % [path, def.scene])
		_check(not def.waves.is_empty(), "%s has no waves" % path)
		for wave in range(1, def.waves.size() + 1):
			var phases: Array[SpawnPhase] = def.wave_phases(wave)
			_check(not phases.is_empty(), "%s wave %d has no phases" % [path, wave])
			for phase: SpawnPhase in phases:
				_check(phase.enemy_type in _enemies and enemy(phase.enemy_type).scene != null,
					"%s wave %d uses %s, which has no scene" % [path, wave, EnemyType.find_key(phase.enemy_type)])

## Permanent upgrades bought with research points. Each level's value replaces the last.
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
