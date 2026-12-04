extends Node
## Game data: towers, enemies, levels and research are Resources in data/, loaded and checked
## here. The economy's fixed numbers are the constants below.
##
## Adding content:
##   Tower:  add a TowerType, a TowerDef .tres in data/towers/, and the tower's scene. The HUD
##           picks it up. To lock it behind research, add a research column whose row-1 upgrade
##           has the tower's name in lower case as its id (e.g. "fireball").
##   Enemy:  add an EnemyType, an EnemyDef .tres in data/enemies/, and its scene. Basic enemies
##           can use slime_base.gd directly with `enemy_type` set in the inspector.
##   Level:  add a LevelDef .tres in data/levels/ (scene, icon, waves) with the next number.
##           Clearing level N unlocks level N + 1.
##   Research: add a ResearchNode to a ResearchColumn in data/research/ (see research_node.gd).
##           The research screen lays it out from its row and lane.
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

const TOWER_DIR: String = "res://data/towers"
const ENEMY_DIR: String = "res://data/enemies"
const LEVEL_DIR: String = "res://data/levels"
const RESEARCH_DIR: String = "res://data/research"

## Gold
const START_GOLD: int = 350
const WAVE_CLEAR_GOLD: int = 100
const SELL_REFUND: float = 0.5 ## Fraction of a tower's total cost refunded when it is sold
const SALVAGE_REFUND: float = 0.8 ## ...with the Salvage research
const INTEREST_RATE: float = 0.05 ## Interest research: share of unspent gold paid per wave clear
const INTEREST_CAP: int = 100

## Research points: earned for progress, never for kills, so replaying doesn't grind.
## A level also pays its LevelDef.win_rp the first time it's won.
const RP_PER_NEW_WAVE: int = 1 ## The first time each wave of a level is cleared

## Seconds between waves before the next one starts on its own (from wave 2 on).
const WAVE_BREAK_TIME: float = 30.0

## Research rules
const CASTLE_BURN_DPS: float = 10 ## Burning arrows
const SCORCH_BONUS: float = 0.2 ## Burning slimes take this much more damage from tower hits

var _towers: Dictionary[TowerType, TowerDef] = {}
var _enemies: Dictionary[EnemyType, EnemyDef] = {}
var _levels: Array[LevelDef] = [] # Level 1 first
var _research_columns: Array[ResearchColumn] = [] # Left to right
var _research: Dictionary[StringName, ResearchNode] = {}
var _tower_research: Dictionary = {} # TowerType -> Array of ResearchNodes that change its stats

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
	for res: Resource in _load_dir(RESEARCH_DIR):
		var column: ResearchColumn = res as ResearchColumn
		if _check(column != null, "%s is not a ResearchColumn" % res.resource_path):
			_research_columns.append(column)
	_research_columns.sort_custom(func(a: ResearchColumn, b: ResearchColumn) -> bool: return a.order < b.order)
	for column in _research_columns:
		for node in column.nodes:
			if _check(node.id not in _research, "Two research upgrades have the id %s" % node.id):
				_research[node.id] = node
			if node.tower != TowerType.NONE:
				if node.tower not in _tower_research:
					_tower_research[node.tower] = []
				_tower_research[node.tower].append(node)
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
	var refund: float = SALVAGE_REFUND if GameState.owns_research(&"salvage") else SELL_REFUND
	return int(tower(t_type).total_cost(lvl, path) * refund)

## ------------------------------
## ---------- RESEARCH ----------
## ------------------------------

func research_columns() -> Array[ResearchColumn]:
	return _research_columns

func research_node(id: StringName) -> ResearchNode:
	return _research.get(id)

func has_research(id: StringName) -> bool:
	return id in _research

## A research upgrade's value at its current level (ResearchNode.values), e.g. castle damage.
func research_value(id: StringName) -> float:
	var node: ResearchNode = _research[id]
	return node.values[mini(GameState.research_level(id), node.values.size() - 1)]

## A tower's stats at a level, with every research upgrade that changes them applied.
func research_stats(t_type: TowerType, lvl: int, path: int) -> Dictionary:
	var stats: Dictionary = tower(t_type).stats(lvl, path).duplicate()
	for node: ResearchNode in _tower_research.get(t_type, []):
		var research_lvl: int = GameState.research_level(node.id)
		var key: String = node.stat_key()
		if research_lvl == 0 or (node.path >= 0 and node.path != path) or not stats.has(key):
			continue
		stats[key] = node.modify(stats[key], research_lvl)
	return stats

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
	_validate_research()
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
		if def.sprite != null:
			var frames: int = def.sprite.get_width() / def.sprite.get_height() # Square frames
			for p in range(-1, def.paths.size()):
				for lvl in range(1, def.max_level() + 1):
					if lvl > def.levels.size() and p < 0:
						continue
					if lvl <= def.levels.size() and p >= 0:
						continue
					_check(def.sprite_frame(lvl, p) < frames, "%s level %d%s uses sprite frame %d, but the sheet has %d" \
						% [path, lvl, "" if p < 0 else " (" + def.paths[p].name + ")", def.sprite_frame(lvl, p), frames])
		if not def.has_paths():
			continue
		if not _check(def.paths.size() == 2 and def.paths[0] != null and def.paths[1] != null,
				"%s needs exactly two paths (or none)" % path):
			continue
		var a: TowerPath = def.paths[0]
		var b: TowerPath = def.paths[1]
		_check(a.levels.size() > 0 and a.levels.size() == b.levels.size(),
			"%s: both paths need the same number of levels" % path)
		# The Upgrade button shows one price before a path is picked, so the first path level must
		# cost the same on both paths. Later levels can differ.
		_check(a.levels.is_empty() or b.levels.is_empty() or a.levels[0].upgrade_cost == b.levels[0].upgrade_cost,
			"%s: both paths must cost the same at level %d (the path choice)" % [path, def.levels.size() + 1])
		for i in mini(a.levels.size(), b.levels.size()):
			for p: TowerPath in [a, b]:
				_check(not p.levels[i].stats.is_empty(), "%s path %s level %d has no stats" % [path, p.name, i + 1])

	for i in _levels.size():
		var def: LevelDef = _levels[i]
		var path: String = def.resource_path
		_check(def.number == i + 1, "Levels must be numbered 1, 2, 3... with no gaps (%s is %d)" % [path, def.number])
		_check(def.win_rp > 0, "%s needs a win_rp (RP for its first win)" % path)
		_check(ResourceLoader.exists(def.scene), "%s: scene not found at %s" % [path, def.scene])
		_check(not def.waves.is_empty(), "%s has no waves" % path)
		for wave in range(1, def.waves.size() + 1):
			var phases: Array[SpawnPhase] = def.wave_phases(wave)
			_check(not phases.is_empty(), "%s wave %d has no phases" % [path, wave])
			for phase: SpawnPhase in phases:
				_check(phase.enemy_type in _enemies and enemy(phase.enemy_type).scene != null,
					"%s wave %d uses %s, which has no scene" % [path, wave, EnemyType.find_key(phase.enemy_type)])

func _validate_research() -> void:
	for column in _research_columns:
		var path: String = column.resource_path
		var spots: Dictionary = {}
		for node in column.nodes:
			var where: String = "%s upgrade %s" % [path, node.id]
			_check(node.row >= 1 and node.lanes >= 1 and node.lane >= 0 and node.lane < node.lanes,
				"%s has an impossible row/lane" % where)
			_check(not spots.has([node.row, node.lane]), "%s sits on top of another upgrade" % where)
			spots[[node.row, node.lane]] = true
			for need in node.requires:
				_check(need in _research, "%s requires %s, which doesn't exist" % [where, need])
			if node.tower != TowerType.NONE:
				_check(node.stat != "", "%s changes a tower but names no stat" % where)
			if node.number_format != "":
				_check(node.number_format.contains("%s") and (not node.values.is_empty() or node.stat != ""),
					"%s: number_format needs a %%s and values or a stat to show" % where)
			if not node.values.is_empty():
				_check(node.values.size() == node.max_level() + 1,
					"%s needs %d values (one without it, then one per level)" % [where, node.max_level() + 1])
