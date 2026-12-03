extends Node
## Damage per second of every tower path (levels 3 and 4 by default), measured in the real game: the tower
## stands a set distance from a stationary target for 30 seconds, against one tank and against a
## line of 10 slimes. No research, no castle arrows. Use it next to the balance bot: this shows
## what each tower is good at, the bot shows how strategies play out.
##
## Run from the project folder:
##   <godot>_console.exe --headless --path . --fixed-fps 60 res://tests/tower_dps.tscn -- [--towers=archer,beam] [--levels=1,2,3,4] [--distances=30,60,90]
## Levels 1-2 are shared, so they're measured once per tower rather than once per path.

const SECONDS: float = 30.0

var towers: Array[GameC.TowerType] = []
var distances: Array[float] = [30.0, 60.0, 90.0]
var levels: Array[int] = [3, 4]

func _ready() -> void:
	GameState.save_enabled = false
	GameState.research_levels = {}
	for arg in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		if parts.size() < 2:
			continue
		if parts[0] == "towers":
			for name in parts[1].split(","):
				towers.append(GameC.TowerType[name.to_upper()])
		elif parts[0] == "levels":
			levels.clear()
			for l in parts[1].split(","):
				levels.append(int(l))
		elif parts[0] == "distances":
			distances.clear()
			for d in parts[1].split(","):
				distances.append(float(d))
	if towers.is_empty():
		for t_type in GameC.tower_types():
			if GameC.tower(t_type).has_paths():
				towers.append(t_type)
	get_tree().current_scene = null # Keep this node alive across scene changes.
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Damage per second against one tank, or a line of 10 slimes, from `distance` pixels away.
func measure(t_type: GameC.TowerType, path: int, lvl: int, crowd: bool, distance: float) -> float:
	LevelState.start_level(1)
	await frames(4)
	var manager: Node = get_tree().current_scene
	manager.find_child("Castle", true, false).set_process(false) # No castle arrows
	var enemy_path: Path2D = manager.find_child("EnemyPath", true, false)
	var spawner: Node = manager.find_child("Spawner", true, false)
	var slimes: Array[SlimeBase] = []
	for i in (10 if crowd else 1):
		spawner.spawn_enemy(GameC.EnemyType.BLUE_SLIME if crowd else GameC.EnemyType.TANK_SLIME)
		var slime: SlimeBase = enemy_path.get_child(enemy_path.get_child_count() - 1)
		slime.progress = 760 + i * 12 # A line along a straight stretch of level 1's path
		slimes.append(slime)
	await frames(2)
	for slime in slimes:
		slime.speed = 0
		slime.max_health = 1000000
		slime.health = 1000000
	var tower: Tower = Tower.create(t_type, Vector2.ZERO)
	manager.add_child(tower)
	tower.global_position = slimes[slimes.size() / 2].get_hit_position() + Vector2(0, distance)
	tower.set_tower_level(lvl, path)
	await frames(int(SECONDS * 60))
	var dealt: int = 0
	for slime in slimes:
		dealt += 1000000 - slime.health
	return dealt / SECONDS

func _run() -> void:
	var lines: PackedStringArray = ["", "| Tower | Level | Distance | vs one tank | vs 10 slimes |", "|---|---|---|---|---|"]
	for t_type in towers:
		var data: TowerDef = GameC.tower(t_type)
		for path in range(-1, data.paths.size()):
			for lvl in levels:
				# Shared levels once (path -1), path levels once per path.
				if lvl > data.max_level() or (lvl <= data.levels.size()) != (path < 0):
					continue
				for distance in distances:
					var single: float = await measure(t_type, path, lvl, false, distance)
					var crowd: float = await measure(t_type, path, lvl, true, distance)
					lines.append("| %s | %d | %dpx | %.0f/s | %.0f/s |" % [data.display_name(path), lvl, distance, single, crowd])
	print("\n".join(lines))
	get_tree().quit()
