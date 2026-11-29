extends Node
## Screenshot of level 1 zoomed in on archer towers (levels 1-4) and green slimes, one of them
## mid-death. Optionally swaps in candidate sprite sheets from anywhere on disk, for comparing art.
##
##   <godot>.exe --path . res://tests/art_preview.tscn -- --out=C:/x/shot.png
##       [--slime=C:/x/slime_green.png] [--tower=C:/x/tower_archer.png] [--level=2] [--zoom=3]
## --zoom=3 shows the whole map at the game's normal camera.

var out_path: String = "user://art_preview.png"
var level: int = 1
var zoom: float = 6
var slime_sheet: Texture2D
var tower_sheet: Texture2D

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
	slimes[-1].take_damage(100)

	var camera: Camera2D = manager.get_node("Camera2D")
	if zoom > 3:
		camera.zoom = Vector2(zoom, zoom)
		camera.global_position = anchor + Vector2(0, -8)
	await get_tree().create_timer(0.12).timeout # Mid-way through the death animation
	get_viewport().get_texture().get_image().save_png(out_path)
	get_tree().quit()
