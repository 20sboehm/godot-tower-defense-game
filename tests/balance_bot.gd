extends Node
## Balance bot: plays levels with scripted strategies, using real gold, as fast as the computer can
## run them, and prints a report. It shows how strategies compare (e.g. all-Volley vs all-Sniper)
## and where each one starts to fail; it can't judge feel or place towers like a person would.
## Never touches the real save file.
##
## Run from the project folder:
##   <godot>_console.exe --headless --path . --fixed-fps 60 res://tests/balance_bot.tscn -- [options]
## Options (all optional):
##   --levels=1,2            levels to play (default: all)
##   --strategies=a,b|all    strategies from STRATEGIES below (default: all)
##   --runs=N                plays per strategy and level; spawns have a little randomness (default 1)
##   --speed=N               game speed while playing (default 8)
##   --research=none|all     none: only unlock the towers the strategy uses; all: every upgrade
##   --out=<file.md>         also write the report to this file
##
## The bot spends gold before every wave. It builds the strategy's `opener` towers first, then
## cycles through `build`. Until it has `min_towers` it builds; after that it upgrades its lowest
## tower (up to that tower's max level), and builds again once every tower is maxed. When the buy
## it wants is too expensive it saves up for it, which beats spreading gold over weak towers (that
## also matches how the playtests went). New towers go on the free spot that covers the most
## path. It starts each wave as soon as the last one is cleared (no early starts).

const A: GameC.TowerType = GameC.TowerType.ARCHER
const F: GameC.TowerType = GameC.TowerType.FIREBALL
const Z: GameC.TowerType = GameC.TowerType.ZAP
const B: GameC.TowerType = GameC.TowerType.BEAM

## Each tower entry is [tower type, path (used at level 3), max level]. `opener` towers are built
## first, then `build` repeats.
const OPENER: Array = [[A, -1, 2], [A, -1, 2]] ## Two level-2 Archers, like a player's start
const STRATEGIES: Dictionary = {
	"volley": {"build": [[A, 1, 4]]},
	"sniper": {"build": [[A, 0, 4]]},
	"archer_mix": {"build": [[A, 1, 4], [A, 0, 4]]},
	"level_2_only": {"build": [[A, -1, 2]]},
	"inferno": {"opener": OPENER, "build": [[F, 0, 4]]},
	"meteor": {"opener": OPENER, "build": [[F, 1, 4]]},
	"storm": {"opener": OPENER, "build": [[Z, 0, 4]]},
	"overcharge": {"opener": OPENER, "build": [[Z, 1, 4]]},
	"focus": {"opener": OPENER, "build": [[B, 0, 4]]},
	"prism": {"opener": OPENER, "build": [[B, 1, 4]]},
	"mixed": {"build": [[A, 1, 4], [F, 1, 4], [A, 0, 4], [Z, 0, 4], [B, 0, 4]]},
}
const SPOT_COVERAGE_RANGE: float = 100 ## Path within this distance counts toward a spot's score
const MAX_FRAMES_PER_LEVEL: int = 60 * 60 * 20 ## Safety stop: 20 minutes of frames

var levels: Array[int] = []
var strategy_names: Array[String] = []
var runs: int = 1
var speed: float = 8
var research: String = "none"
var out_path: String = ""

func _ready() -> void:
	GameState.save_enabled = false
	_read_args()
	get_tree().current_scene = null # Keep this node alive across scene changes.
	_run.call_deferred()

func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		var value: String = parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"levels":
				for v in value.split(","):
					levels.append(int(v))
			"strategies":
				if value != "all":
					strategy_names.assign(value.split(","))
			"runs":
				runs = maxi(int(value), 1)
			"speed":
				speed = maxf(float(value), 1)
			"research":
				research = value
			"out":
				out_path = value
	if levels.is_empty():
		for level in range(1, GameC.level_count() + 1):
			levels.append(level)
	if strategy_names.is_empty():
		strategy_names.assign(STRATEGIES.keys())
	for name in strategy_names:
		if name not in STRATEGIES:
			push_error("Unknown strategy '%s'. Known: %s" % [name, ", ".join(STRATEGIES.keys())])
			get_tree().quit(1)

func _run() -> void:
	var lines: PackedStringArray = []
	lines.append("# Balance bot report")
	lines.append("")
	lines.append("Game v%s, research: %s, speed %sx, %d run(s) each." % [
		ProjectSettings.get_setting("application/config/version"), research, speed, runs])
	lines.append("")
	lines.append("| Level | Strategy | Result | Waves cleared | Castle HP | Stars | Towers (levels) | Gold spent | Gold left |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	var details: PackedStringArray = []
	for level in levels:
		for name in strategy_names:
			for run in runs:
				var result: Dictionary = await play(level, name)
				lines.append("| %d | %s | %s | %d/%d | %d/%d | %d | %s | %d | %d |" % [level, name,
					"won" if result["won"] else "lost on wave %d" % result["lost_on"],
					result["cleared"], result["waves"], result["castle_hp"], result["castle_max"],
					result["stars"], result["towers"], result["spent"], result["gold_left"]])
				details.append("- Level %d, %s: castle damage per wave: %s" % [level, name, " ".join(result["damage_by_wave"])])
				print("  done: level %d, %s, %s" % [level, name, "won" if result["won"] else "lost on wave %d" % result["lost_on"]])
	lines.append("")
	lines.append("Castle damage per wave (a dash means the wave wasn't reached):")
	lines.append("")
	lines.append_array(details)
	var report: String = "\n".join(lines)
	print("\n" + report)
	if out_path != "":
		var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
		if file:
			file.store_string(report + "\n")
		else:
			push_error("Couldn't write %s" % out_path)
	get_tree().quit()

## ---------------------------------
## ---------- ONE PLAY ----------
## ---------------------------------

func set_research(strategy: Dictionary) -> void:
	GameState.research_levels = {}
	if research == "all":
		for column in GameC.research_columns():
			for node in column.nodes:
				if not node.starts_owned():
					GameState.research_levels[String(node.id)] = node.max_level()
		return
	for entry: Array in strategy["build"] + strategy.get("opener", []):
		GameState.research_levels[String(GameC.TowerType.find_key(entry[0])).to_lower()] = 1

func play(level: int, name: String) -> Dictionary:
	var strategy: Dictionary = STRATEGIES[name]
	set_research(strategy)
	LevelState.start_level(level)
	for i in 3:
		await get_tree().process_frame
	var manager: Node = get_tree().current_scene
	var castle: Castle = manager.find_child("Castle", true, false)
	LevelState.set_time_scale(speed)

	var spots: Array[Vector2] = rank_spots(manager)
	var towers: Array[Tower] = []
	var spent: Array[int] = [0]
	var damage_by_wave: PackedStringArray = []
	var hp_before: int = castle.current_health
	var frames: int = 0
	while not LevelState.is_level_over() and frames < MAX_FRAMES_PER_LEVEL:
		if not LevelState.wave_active and LevelState.can_start_wave():
			if LevelState.waves_started > 0:
				damage_by_wave.append(str(hp_before - castle.current_health))
			spend(manager, strategy, towers, spots, spent)
			hp_before = castle.current_health if is_instance_valid(castle) else 0
			SignalBus.wave_start.emit()
		await get_tree().process_frame
		frames += 1
	var castle_hp: int = castle.current_health if is_instance_valid(castle) else 0
	damage_by_wave.append(str(hp_before - castle_hp) if LevelState.level_won else "lost")
	while damage_by_wave.size() < LevelState.wave_count():
		damage_by_wave.append("-")

	var levels_built: PackedStringArray = []
	for tower in towers:
		if is_instance_valid(tower):
			levels_built.append(str(tower.lvl))
	var result: Dictionary = {
		"won": LevelState.level_won,
		"lost_on": LevelState.waves_started,
		"cleared": LevelState.waves_cleared,
		"waves": LevelState.wave_count(),
		"castle_hp": castle_hp,
		"castle_max": int(GameC.research_value(&"castle_health")),
		"stars": LevelState.stars_earned,
		"towers": "%d (%s)" % [levels_built.size(), ",".join(levels_built)],
		"spent": spent[0],
		"gold_left": LevelState.gold,
		"damage_by_wave": damage_by_wave,
	}
	LevelState.set_time_scale(1)
	return result

## Buys towers and upgrades until nothing more is affordable.
func spend(manager: Node, strategy: Dictionary, towers: Array[Tower], spots: Array[Vector2], spent: Array[int]) -> void:
	var opener: Array = strategy.get("opener", [])
	# Upgrade the opener before saving up for the strategy's own towers.
	var min_towers: int = strategy.get("min_towers", opener.size() if opener.size() > 0 else 2)
	for attempt in 200:
		towers.assign(towers.filter(func(t: Tower) -> bool: return is_instance_valid(t)))
		var lowest: Tower = null
		for tower in towers:
			if tower.lvl < tower.get_meta("max_level") and (lowest == null or tower.lvl < lowest.lvl):
				lowest = tower
		var upgrade_cost: int = lowest.get_upgrade_cost() if lowest else -1
		var next: Array = opener[towers.size()] if towers.size() < opener.size() 			else strategy["build"][(towers.size() - opener.size()) % strategy["build"].size()]
		var build_cost: int = GameC.tower(next[0]).cost
		var wants_upgrade: bool = towers.size() >= min_towers and lowest != null
		if wants_upgrade and LevelState.gold < upgrade_cost:
			break # Save up for it.
		if not wants_upgrade and (LevelState.gold < build_cost or spots.is_empty()):
			break
		if wants_upgrade:
			LevelState.tower_selection = lowest
			SignalBus.upgrade_tower.emit(lowest.get_meta("path") if lowest.needs_path_choice() else -1)
			spent[0] += upgrade_cost
		else:
			var tower: Tower = null
			while tower == null and not spots.is_empty():
				tower = manager.try_build_tower(next[0], spots.pop_front())
			if tower == null:
				break # Out of room.
			tower.set_meta("path", next[1])
			tower.set_meta("max_level", mini(next[2], tower.data().max_level()))
			towers.append(tower)
			spent[0] += build_cost
	LevelState.tower_selection = null

## Buildable spots near the path, best first: the score is how much path lies within range.
func rank_spots(manager: Node) -> Array[Vector2]:
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var points: PackedVector2Array = path.curve.get_baked_points()
	var global_points: PackedVector2Array = []
	for i in range(0, points.size(), 4):
		global_points.append(path.to_global(points[i]))
	var seen: Dictionary = {}
	var scored: Array = []
	for p in global_points:
		for dx in range(-64, 65, 16):
			for dy in range(-64, 65, 16):
				var spot: Vector2 = manager.calc_grid_pos(p + Vector2(dx, dy))
				if seen.has(spot):
					continue
				seen[spot] = true
				if not manager.is_buildable(spot):
					continue
				var score: int = 0
				for q in global_points:
					if spot.distance_to(q) <= SPOT_COVERAGE_RANGE:
						score += 1
				scored.append([score, spot])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var spots: Array[Vector2] = []
	for entry: Array in scored:
		spots.append(entry[1])
	return spots
