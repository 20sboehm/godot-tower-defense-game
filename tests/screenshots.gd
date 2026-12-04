extends Node
## Saves screenshots of every menu and of a level's HUD in its main states, for checking UI by eye.
## Run (needs a window, not --headless):
##   <godot>.exe --path . res://tests/screenshots.tscn -- --out=C:/some/folder
## Never touches the real save file.

var out_dir: String = "user://screenshots"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameState.save_enabled = false
	GameState.highest_level_cleared = 1
	# A few research upgrades bought, so the research screen shows every state.
	GameState.research_levels = {"fireball": 1, "zap": 1, "quick_draw": 2, "headhunter": 1, "blast_size": 1,
		"castle_damage": 2, "castle_fire_rate": 1, "scout": 1}
	GameState.rp = 450
	get_window().size = Vector2i(1920, 1080)
	get_tree().current_scene = null
	_run.call_deferred()

func save(file: String) -> void:
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(file))

func wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame

func shot(scene: String, file: String) -> void:
	get_tree().change_scene_to_file(scene)
	await wait(10)
	save(file)

func _run() -> void:
	await shot("res://ui/scenes/menu_main.tscn", "menu_main.png")
	await shot("res://ui/scenes/menu_command_center.tscn", "menu_command_center.png")
	await shot("res://ui/scenes/menu_level_select.tscn", "menu_level_select.png")
	await shot("res://ui/scenes/menu_research.tscn", "menu_research.png")
	get_tree().current_scene.select(&"castle_damage") # Its details show the numbers per level
	await wait(3)
	save("menu_research_selected.png")
	await shot("res://ui/scenes/menu_settings.tscn", "menu_settings.png")

	# In a level: a few towers, a wave running, one tower selected. Level 1 not won yet (best wave
	# 3), so the RP messages and the win panel show a first win.
	GameState.highest_level_cleared = 0
	GameState.best_waves = {"1": 3}
	LevelState.start_level(1)
	await wait(5)
	var manager: Node = get_tree().current_scene
	LevelState.gold = 1400
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var points: PackedVector2Array = path.curve.get_baked_points()
	var built: Array[Tower] = []
	var types: Array = [GameC.TowerType.ARCHER, GameC.TowerType.FIREBALL, GameC.TowerType.ZAP]
	for i in range(20, points.size(), 40):
		var tower: Tower = manager.try_build_tower(types[built.size() % 3],
			manager.calc_grid_pos(path.to_global(points[i]) + Vector2(0, -32)))
		if tower:
			built.append(tower)
		if built.size() >= 6:
			break
	built[1].set_tower_level(2)
	LevelState.waves_started = 5 # The next wave started is wave 6
	LevelState.waves_cleared = 5
	SignalBus.wave_start.emit()
	await wait(240)
	LevelState.tower_selection = built[1]
	await wait(2)
	save("hud_level.png")

	# The tower info panel for every tower type: level 1 (and the Upgrade preview), the branch
	# point (hovering path B, then path A picked) and each path at max level.
	var hud_node: Node = manager.find_child("HUD", true, false)
	var spot_index: int = 0
	for t_type in GameC.tower_types():
		var data: TowerDef = GameC.tower(t_type)
		var states: Array = [[1, -1]]
		if data.has_paths():
			states.append([data.levels.size(), -1])
			for p in data.paths.size():
				states.append([data.max_level(), p])
		else:
			states.append([data.max_level(), -1])
		for state: Array in states:
			var tower: Tower = null
			while tower == null and spot_index < points.size():
				tower = manager.try_build_tower(t_type, manager.calc_grid_pos(
					path.to_global(points[spot_index]) + Vector2(0, 32)))
				spot_index += 7
			if tower == null:
				continue
			LevelState.gold = 100000
			tower.set_tower_level(state[0], state[1])
			LevelState.tower_selection = tower
			await wait(2)
			var name: String = "panel_%s_%d%s" % [GameC.TowerType.find_key(t_type).to_lower(), state[0],
				"" if state[1] < 0 else "_" + data.paths[state[1]].name.to_lower()]
			save(name + ".png")
			if tower.needs_path_choice():
				hud_node.upgrade_selected_tower()
				hud_node.path_choice.hovered_path = 0 # Its range shows as a ring on the map
				await wait(2)
				save(name + "_path_choice.png")
				hud_node.path_choice.close()
			elif state[0] == 1:
				hud_node.show_upgrade_preview(true)
				await wait(2) # The map draws the range ring a frame later
				save(name + "_hover.png")
				hud_node.show_upgrade_preview(false)

	# Placing a tower
	LevelState.tower_selection = null
	SignalBus.update_building_selection.emit(GameC.TowerType.ARCHER)
	Input.warp_mouse(Vector2(1100, 560))
	await wait(3)
	save("hud_building.png")
	SignalBus.update_building_selection.emit(GameC.TowerType.ARCHER)

	# Paused
	var hud: Node = manager.find_child("HUD", true, false)
	hud.set_paused(true)
	await wait(2)
	save("hud_paused.png")
	hud.set_paused(false)

	# Won, after clearing 5 new waves this run
	LevelState.run_best_wave = 8
	LevelState.rp_from_waves = 5
	LevelState.earned_rp = 5
	manager.end_level(true)
	await wait(3)
	save("hud_won.png")

	# Lost on a later try, two waves past the best
	GameState.highest_level_cleared = 0
	GameState.best_waves = {"1": 3}
	LevelState.start_level(1)
	await wait(5)
	manager = get_tree().current_scene
	LevelState.run_best_wave = 5
	LevelState.rp_from_waves = 2
	LevelState.earned_rp = 2
	manager.end_level(false)
	await wait(3)
	save("hud_lost.png")
	get_tree().quit()
