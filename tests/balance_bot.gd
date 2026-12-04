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
##   --research=none|all|list  none: only unlock the towers the strategy uses; all: every upgrade;
##                           or a list like fireball,castle_health=4 (id=level, level 1 if left out),
##                           on top of the strategy's towers
##   --start-gold=N          override starting gold (e.g. to see past an early wall)
##   --policy=value|order    how it spends gold (default value; see below)
##   --log                   print every purchase (wave, what, cost, gold left)
##   --out=<file.md>         also write the report to this file
##
## The bot spends gold before every wave. Towers come from the strategy: its `opener` towers
## first, then it cycles through `build`; each tower follows its entry's path up to its max level.
## New towers go on the free spot that covers the most path within the tower's own range. It
## starts each wave as soon as the last one is cleared (no early starts).
##
## Policy "value" (default): each option (build the next tower, or upgrade any tower) is scored by
## estimated damage per second gained per gold (est_dps: damage, speed, arrows, pierce, blasts,
## burn, chains, power shots, and range, since a longer reach keeps slimes under fire longer).
## It buys the best option. If that's too expensive, it saves for it only when the next wave's
## gold will cover it and the castle took no damage last wave; otherwise it buys the best option
## it can afford now. `opener` only sets which towers get built first.
## Policy "order" (the old one): build `min_towers` (default 2, or the opener's size), then
## upgrade the lowest tower to its max, build again once all are maxed, and save for whatever is
## next.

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
	# Level 1 after the Fireball unlock: one level-2 Archer, a Fireball, then Archer paths.
	"archer_inferno": {"opener": [[A, -1, 2]], "build": [[F, 0, 4], [A, 0, 4], [A, 1, 4]]},
	"archer_meteor": {"opener": [[A, -1, 2]], "build": [[F, 1, 4], [A, 0, 4], [A, 1, 4]]},
	# Fireball softens crowds, Volley cleans up.
	"volley_inferno": {"opener": [[A, 1, 4], [F, 0, 4]], "build": [[A, 1, 4], [F, 0, 4]]},
	"volley_meteor": {"opener": [[A, 1, 4], [F, 1, 4]], "build": [[A, 1, 4], [F, 1, 4]]},
	"inferno": {"opener": OPENER, "build": [[F, 0, 4]]},
	"meteor": {"opener": OPENER, "build": [[F, 1, 4]]},
	"storm": {"opener": OPENER, "build": [[Z, 0, 4]]},
	"overcharge": {"opener": OPENER, "build": [[Z, 1, 4]]},
	"focus": {"opener": OPENER, "build": [[B, 0, 4]]},
	"prism": {"opener": OPENER, "build": [[B, 1, 4]]},
	"mixed": {"build": [[A, 1, 4], [F, 1, 4], [A, 0, 4], [Z, 0, 4], [B, 0, 4]]},
}
## Value policy: a new tower's score is multiplied by this divided by the square root of the
## towers owned (x2 with one tower, x1.4 with two, x1 with four), because early on another tower
## covers more of the path and splits crowds, which the damage estimate doesn't see.
var build_bonus: float = 2.0
const SPOT_COVERAGE_RANGE: float = 100 ## Path within this distance counts toward a spot's score
const MAX_FRAMES_PER_LEVEL: int = 60 * 60 * 20 ## Safety stop: 20 minutes of frames

var levels: Array[int] = []
var strategy_names: Array[String] = []
var runs: int = 1
var speed: float = 8
var research: String = "none"
var start_gold: int = -1 ## -1: the game's own starting gold
var out_path: String = ""
var policy: String = "value"
var log_buys: bool = false
var path_points: PackedVector2Array = [] ## Points along the level's path, for placing towers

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
			"start-gold":
				start_gold = int(value)
			"policy":
				policy = value
			"log":
				log_buys = true
			"build-bonus":
				build_bonus = float(value)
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
	lines.append("Game v%s, policy: %s, research: %s, starting gold: %s, speed %sx, %d run(s) each." % [
		ProjectSettings.get_setting("application/config/version"), policy, research,
		"normal" if start_gold < 0 else str(start_gold), speed, runs])
	lines.append("")
	lines.append("| Level | Strategy | Result | Waves cleared | Castle HP | RP | Towers (levels) | Gold spent | Gold left |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	var details: PackedStringArray = []
	for level in levels:
		for name in strategy_names:
			for run in runs:
				var result: Dictionary = await play(level, name)
				lines.append("| %d | %s | %s | %d/%d | %d/%d | %d | %s | %d | %d |" % [level, name,
					"won" if result["won"] else "lost on wave %d" % result["lost_on"],
					result["cleared"], result["waves"], result["castle_hp"], result["castle_max"],
					result["rp"], result["towers"], result["spent"], result["gold_left"]])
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
	if research != "none":
		for item in research.split(","):
			var parts: PackedStringArray = item.split("=")
			if not GameC.has_research(StringName(parts[0])):
				push_error("Unknown research '%s'" % parts[0])
				continue
			GameState.research_levels[parts[0]] = int(parts[1]) if parts.size() > 1 else 1
	for entry: Array in strategy["build"] + strategy.get("opener", []):
		GameState.research_levels[String(GameC.TowerType.find_key(entry[0])).to_lower()] = 1

func play(level: int, name: String) -> Dictionary:
	var strategy: Dictionary = STRATEGIES[name]
	set_research(strategy)
	# Play as a first try at this level, so the RP column shows what a new player would earn.
	GameState.best_waves = {}
	GameState.highest_level_cleared = level - 1
	LevelState.start_level(level)
	for i in 3:
		await get_tree().process_frame
	var manager: Node = get_tree().current_scene
	var castle: Castle = manager.find_child("Castle", true, false)
	LevelState.set_time_scale(speed)
	if start_gold >= 0:
		LevelState.gold = start_gold

	var spots: Array[Vector2] = rank_spots(manager)
	var towers: Array[Tower] = []
	var spent: Array[int] = [0]
	var damage_by_wave: PackedStringArray = []
	var hp_before: int = castle.current_health
	var frames: int = 0
	while not LevelState.is_level_over() and frames < MAX_FRAMES_PER_LEVEL:
		if not LevelState.wave_active and LevelState.can_start_wave():
			var hurt: bool = false
			if LevelState.waves_started > 0:
				damage_by_wave.append(str(hp_before - castle.current_health))
				hurt = castle.current_health < hp_before
			if policy == "order":
				spend(manager, strategy, towers, spots, spent)
			else:
				spend_by_value(manager, strategy, towers, spots, spent, hurt)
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
		"rp": LevelState.earned_rp,
		"towers": "%d (%s)" % [levels_built.size(), ",".join(levels_built)],
		"spent": spent[0],
		"gold_left": LevelState.gold,
		"damage_by_wave": damage_by_wave,
	}
	LevelState.set_time_scale(1)
	return result

## Value policy (see the header): buys the most damage per gold until it decides to save.
func spend_by_value(manager: Node, strategy: Dictionary, towers: Array[Tower], spots: Array[Vector2],
		spent: Array[int], hurt: bool) -> void:
	var opener: Array = strategy.get("opener", [])
	for attempt in 200:
		towers.assign(towers.filter(func(t: Tower) -> bool: return is_instance_valid(t)))
		var next: Array = opener[towers.size()] if towers.size() < opener.size() \
			else strategy["build"][(towers.size() - opener.size()) % strategy["build"].size()]
		var options: Array = [] # [value, cost, tower or null for a build]
		if not spots.is_empty():
			var build_stats: Dictionary = GameC.research_stats(next[0], 1, -1)
			var build_cost: int = GameC.tower(next[0]).cost
			var bonus: float = build_bonus / sqrt(maxi(towers.size(), 1))
			options.append([est_dps(build_stats) / build_cost * bonus, build_cost, null])
		for tower in towers:
			if tower.lvl >= tower.get_meta("max_level"):
				continue
			var path: int = tower.get_meta("path") if tower.lvl + 1 > tower.data().levels.size() else -1
			var after: Dictionary = GameC.research_stats(tower.tower_type, tower.lvl + 1, path)
			var cost: int = tower.get_upgrade_cost()
			options.append([(est_dps(after) - est_dps(tower.stats)) / cost, cost, tower])
		if options.is_empty():
			return
		options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var pick: Array = options[0]
		if LevelState.gold < pick[1]:
			var income: int = next_wave_income()
			if not hurt and LevelState.gold + income >= pick[1]:
				return # Save for it: next wave pays for it.
			var affordable: Array = options.filter(func(o: Array) -> bool: return o[1] <= LevelState.gold)
			if affordable.is_empty():
				return
			pick = affordable[0] # Already sorted best first
		var what: String
		if pick[2] == null:
			var tower: Tower = null
			while tower == null and not spots.is_empty():
				tower = manager.try_build_tower(next[0], take_best_spot(spots, next[0]))
			if tower == null:
				return # Out of room.
			tower.set_meta("path", next[1])
			tower.set_meta("max_level", mini(next[2], tower.data().max_level()))
			towers.append(tower)
			what = "build %s #%d" % [tower.data().label, towers.size()]
		else:
			var tower: Tower = pick[2]
			LevelState.tower_selection = tower
			SignalBus.upgrade_tower.emit(tower.get_meta("path") if tower.needs_path_choice() else -1)
			LevelState.tower_selection = null
			what = "upgrade #%d to %s level %d" % [towers.find(tower) + 1, tower.data().display_name(tower.path), tower.lvl]
		spent[0] += pick[1]
		if log_buys:
			print("    before wave %d: %s for %d (value %.3f), %d gold left" % [LevelState.next_wave(), what, pick[1], pick[0], LevelState.gold])

## Gold the next wave pays: its kill gold plus the wave clear.
func next_wave_income() -> int:
	var wave: int = LevelState.next_wave()
	if wave > LevelState.wave_count():
		return 0
	var gold: int = GameC.WAVE_CLEAR_GOLD
	for phase: SpawnPhase in GameC.level(LevelState.level).wave_phases(wave):
		gold += phase.count * GameC.enemy(phase.enemy_type).gold_award
	return gold

## A rough damage-per-second score for a tower's stats, for comparing buys. Crowd effects (pierce,
## blasts, chains) count as hitting a few slimes; range scales it, since slimes stay in a longer
## reach for longer. Not a measurement: tests/tower_dps.tscn measures the real numbers.
static func est_dps(stats: Dictionary) -> float:
	var damage: float = stats.get("damage", 0)
	if damage <= 0:
		return 0.0
	var hits: float = stats.get("arrows", 1) * stats.get("beams", 1)
	if stats.has("crit_every"):
		var every: float = stats["crit_every"]
		damage *= (every - 1 + stats.get("crit_mult", 1)) / every
	var crowd: float = 1.0 + 0.5 * (stats.get("pierce", 1) - 1)
	if stats.has("blast_radius"):
		crowd *= 2.5 * stats["blast_radius"] / 35.0
		damage += stats.get("burn_dps", 0) * 2.0 # Burns for 2s
	if stats.has("zap_count"):
		crowd *= 1.0 + 0.5 * (stats["zap_count"] - 1)
	var reach: float = stats.get("atk_range", 100) / 100.0
	return damage * hits / stats.get("atk_cooldown", 1.0) * crowd * reach

## Order policy (the old one): buys towers and upgrades until nothing more is affordable.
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
				tower = manager.try_build_tower(next[0], take_best_spot(spots, next[0]))
			if tower == null:
				break # Out of room.
			tower.set_meta("path", next[1])
			tower.set_meta("max_level", mini(next[2], tower.data().max_level()))
			towers.append(tower)
			spent[0] += build_cost
	LevelState.tower_selection = null

## Removes and returns the free spot that covers the most path within the tower's level-1 range
## (so a short-range Fireball sits close to the path). Ties go to the spot ranked first.
func take_best_spot(spots: Array[Vector2], t_type: GameC.TowerType) -> Vector2:
	var reach: float = GameC.tower(t_type).stats(1, -1)["atk_range"]
	var best: int = 0
	var best_score: int = -1
	for i in spots.size():
		var score: int = 0
		for q in path_points:
			if spots[i].distance_to(q) <= reach:
				score += 1
		if score > best_score:
			best = i
			best_score = score
	var spot: Vector2 = spots[best]
	spots.remove_at(best)
	return spot

## Buildable spots near the path, best first: the score is how much path lies within range.
## Also fills `path_points`.
func rank_spots(manager: Node) -> Array[Vector2]:
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var points: PackedVector2Array = path.curve.get_baked_points()
	var global_points: PackedVector2Array = []
	for i in range(0, points.size(), 4):
		global_points.append(path.to_global(points[i]))
	path_points = global_points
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
