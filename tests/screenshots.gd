extends Node
## Saves screenshots of each menu and a level in progress, for checking layouts by eye.
## Run (needs a window, not --headless):
##   <godot>.exe --path . res://tests/screenshots.tscn -- --out=C:/some/folder

var out_dir: String = "user://screenshots"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameState.save_enabled = false
	GameState.highest_level_cleared = 1
	GameState.unlocked_towers.assign(["FIREBALL", "ZAP"])
	GameState.rp = 450
	get_window().size = Vector2i(1920, 1080)
	get_tree().current_scene = null
	_run.call_deferred()

func shot(scene: String, file: String) -> void:
	get_tree().change_scene_to_file(scene)
	await wait(10)
	save(file)

func save(file: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(file))

func wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame

func _run() -> void:
	await shot("res://ui/scenes/menu_level_select.tscn", "level_select.png")
	await shot("res://ui/scenes/menu_tower_unlocks.tscn", "tower_unlocks.png")
	await shot("res://ui/scenes/menu_upgrade.tscn", "upgrades.png")
	
	LevelState.start_level(1)
	await wait(5)
	var manager: Node = get_tree().current_scene
	LevelState.gold = 5000
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var points: PackedVector2Array = path.curve.get_baked_points()
	var built: Array[Tower] = []
	var types: Array = [GameC.TowerType.ARCHER, GameC.TowerType.FIREBALL, GameC.TowerType.ZAP]
	for i in range(20, points.size(), 40):
		var tower: Tower = manager.try_build_tower(types[built.size() % 3], manager.calc_grid_pos(path.to_global(points[i]) + Vector2(0, -32)))
		if tower:
			built.append(tower)
		if built.size() >= 6:
			break
	LevelState.wave = 6
	SignalBus.wave_start.emit()
	await wait(240)
	LevelState.tower_selection = built[1]
	await wait(2)
	save("level_1.png")
	get_tree().quit()
