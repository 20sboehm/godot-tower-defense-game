extends Node
## Screenshot of level 1 zoomed in on archer towers (levels 1-4) and green slimes, one of them
## mid-death. Optionally swaps in candidate sprite sheets from anywhere on disk, for comparing art.
##
##   <godot>.exe --path . res://tests/art_preview.tscn -- --out=C:/x/shot.png
##       [--slime=C:/x/slime_green.png] [--tower=C:/x/tower_archer.png] [--level=2] [--zoom=3]
##       [--slime-dir=C:/x/sheets] [--empty] [--showcase]
## --zoom=3 shows the whole map at the game's normal camera.
## --slime-dir swaps every slime's sheet for the file with the same name in that folder.

var out_path: String = "user://art_preview.png"
var level: int = 1
var zoom: float = 6
var empty: bool = false # --empty: just the map, no towers or slimes (used for level select thumbnails)
var showcase: bool = false # --showcase: every tower type fighting every slime type
var slime_sheet: Texture2D
var tower_sheet: Texture2D
var slime_dir: String = ""

## Swaps a slime's sheet for the same-named file in --slime-dir, if one exists.
func apply_slime_dir(slime: SlimeBase) -> void:
	if slime_dir == "":
		return
	var file: String = slime_dir.path_join(slime.sprite_2d.texture.resource_path.get_file())
	if FileAccess.file_exists(file):
		slime.sprite_2d.texture = ImageTexture.create_from_image(Image.load_from_file(file))

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
		elif arg.begins_with("--slime="):
			slime_sheet = ImageTexture.create_from_image(Image.load_from_file(arg.trim_prefix("--slime=")))
		elif arg.begins_with("--tower="):
			tower_sheet = ImageTexture.create_from_image(Image.load_from_file(arg.trim_prefix("--tower=")))
		elif arg.begins_with("--level="):
			level = int(arg.trim_prefix("--level="))
		elif arg.begins_with("--zoom="):
			zoom = float(arg.trim_prefix("--zoom="))
		elif arg == "--empty":
			empty = true
		elif arg == "--showcase":
			showcase = true
		elif arg.begins_with("--slime-dir="):
			slime_dir = arg.trim_prefix("--slime-dir=")
	GameState.save_enabled = false
	get_window().size = Vector2i(1920, 1080)
	get_tree().current_scene = null
	_run.call_deferred()

func wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame

func _run() -> void:
	LevelState.start_level(level)
	await wait(5)
	var manager: Node = get_tree().current_scene
	var hud: Control = manager.find_child("HUD", true, false)
	hud.visible = false
	LevelState.gold = 100000
	if empty:
		await wait(5)
		get_viewport().get_texture().get_image().save_png(out_path)
		get_tree().quit()
		return
	if showcase:
		await _showcase(manager)
		return

	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var spawner: Node = manager.find_child("Spawner", true, false)
	var length: float = path.curve.get_baked_length()

	# Find a row of four buildable spots next to the path.
	var anchor: Vector2
	var tower_spots: Array[Vector2] = []
	for ratio in [0.22, 0.3, 0.4, 0.5, 0.6]:
		anchor = path.to_global(path.curve.sample_baked(length * ratio))
		for dy: float in [-40, 40, -56, 56]:
			tower_spots.clear()
			for i in 4:
				var spot: Vector2 = manager.calc_grid_pos(anchor + Vector2(-48 + i * 32, dy))
				if manager.is_buildable(spot):
					tower_spots.append(spot)
			if tower_spots.size() == 4:
				break
		if tower_spots.size() == 4:
			break

	for i in tower_spots.size():
		var tower: Tower = manager.try_build_tower(GameC.TowerType.ARCHER, tower_spots[i])
		tower.set_tower_level(i + 1)
		tower.set_process(false)
		tower.cooldown_indicator.visible = false
		if tower_sheet:
			tower.sprite.texture = tower_sheet
	LevelState.tower_selection = null

	# Slimes along the path near the towers; the last one dies for the screenshot.
	var slimes: Array[SlimeBase] = []
	for i in 5:
		spawner.spawn_enemy(GameC.EnemyType.GREEN_SLIME)
	for node in path.get_children():
		if node is SlimeBase:
			slimes.append(node)
	for i in slimes.size():
		var slime: SlimeBase = slimes[i]
		slime.progress = path.curve.get_closest_offset(path.to_local(anchor)) + (i - 2) * 28
		slime.speed = 0
		if slime_sheet:
			slime.sprite_2d.texture = slime_sheet
	await wait(10)
	slimes[-1].take_damage(slimes[-1].max_health) # Show the death animation

	var camera: Camera2D = manager.get_node("Camera2D")
	if zoom > 3:
		camera.zoom = Vector2(zoom, zoom)
		camera.global_position = anchor + Vector2(0, -8)
	await get_tree().create_timer(0.12).timeout # Mid-way through the death animation
	get_viewport().get_texture().get_image().save_png(out_path)
	get_tree().quit()

## Every tower type (mixed levels) along the path, with every slime type walking into them.
func _showcase(manager: Node) -> void:
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var spawner: Node = manager.find_child("Spawner", true, false)
	var points: PackedVector2Array = path.curve.get_baked_points()
	var types: Array[GameC.TowerType] = GameC.tower_types()
	var built: int = 0
	for i in range(int(points.size() * 0.35), points.size(), 9):
		if built >= 14:
			break
		for offset: Vector2 in [Vector2(0, -32), Vector2(0, 32), Vector2(32, 0), Vector2(-32, 0)]:
			var t_type: GameC.TowerType = types[built % types.size()]
			var tower: Tower = manager.try_build_tower(t_type, manager.calc_grid_pos(path.to_global(points[i]) + offset))
			if tower:
				# Mixed levels, and both paths for towers that have them.
				tower.set_tower_level(1 + (built / types.size()) % GameC.tower(t_type).max_level(), built % 2)
				built += 1
				break
	LevelState.tower_selection = null
	var enemies: Array = [GameC.EnemyType.GREEN_SLIME, GameC.EnemyType.BLUE_SLIME, GameC.EnemyType.BLACK_SLIME,
		GameC.EnemyType.TANK_SLIME, GameC.EnemyType.HEALER_SLIME, GameC.EnemyType.ICE_SLIME,
		GameC.EnemyType.SLIME_BOSS_ONE]
	var length: float = path.curve.get_baked_length()
	for i in 21:
		spawner.spawn_enemy(enemies[i % enemies.size()])
	var index: int = 0
	for node in path.get_children():
		if node is SlimeBase:
			node.progress = length * 0.3 + index * 34
			apply_slime_dir(node)
			index += 1
	await get_tree().create_timer(2.2).timeout
	get_viewport().get_texture().get_image().save_png(out_path)
	get_tree().quit()
