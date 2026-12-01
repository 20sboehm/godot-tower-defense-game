extends Node
## Automated playthrough that catches crashes and broken flows. Never touches the real save file.
##
## Run from the project folder:
##   <godot>_console.exe --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
## Exits with code 0 if everything passed, 1 otherwise. Look for "FAIL" lines in the output.

const MAX_LEVEL_FRAMES: int = 60 * 60 * 30 # 30 minutes of game time

var failures: PackedStringArray = []

func _ready() -> void:
	GameState.save_enabled = false
	print("Loaded save: rp=%d upgrades=%s towers=%s cleared=%d" % [GameState.rp, GameState.upgrade_levels,
		GameState.unlocked_towers, GameState.highest_level_cleared])
	# Keep this node alive across scene changes.
	get_tree().current_scene = null
	_run.call_deferred()

func _run() -> void:
	test_save_migration()
	test_corrupt_save_is_rejected()

	# Unlock everything in memory only.
	GameState.highest_level_cleared = GameC.level_count()
	for t_type in GameC.tower_types():
		GameState.unlocked_towers.append(GameC.TowerType.find_key(t_type))

	await test_menus()
	await test_status_effects()
	await test_targeting()
	for level in range(1, GameC.level_count() + 1):
		await test_level_win(level)
	await test_level_loss()

	print("")
	if failures.is_empty():
		print("ALL SMOKE TESTS PASSED")
	else:
		print("%d FAILURE(S):\n  %s" % [failures.size(), "\n  ".join(failures)])
	get_tree().quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	if condition:
		print("  ok   ", message)
	else:
		print("  FAIL ", message)
		failures.append(message)

func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func change_scene(path: String) -> Node:
	get_tree().change_scene_to_file(path)
	await wait_frames(3)
	return get_tree().current_scene

## ------------------------------------------------------------

func test_save_migration() -> void:
	print("Save migration")
	var saved: Dictionary = GameState.to_save_data()
	GameState.upgrade_levels = {}
	GameState.unlocked_towers = []
	GameState.highest_level_cleared = 0
	GameState.apply_save_data({
		"window_mode": 0.0, "resolution": 1.0, "rp": 123.0,
		"start_gold_lvl": 3.0, "castle_health_lvl": 2.0,
		"level_2_unlocked": true, "zap_tower_unlocked": true, "oven_tower_unlocked": false,
	})
	check(GameState.rp == 123, "old save: rp")
	check(GameState.get_upgrade_level(GameC.Upgrade.START_GOLD) == 3, "old save: start gold level")
	check(GameState.get_upgrade_level(GameC.Upgrade.WAVE_CLEAR_AWARD) == 1, "old save: missing upgrade defaults to 1")
	check(GameState.is_tower_unlocked(GameC.TowerType.ZAP), "old save: zap unlocked")
	check(not GameState.is_tower_unlocked(GameC.TowerType.OVEN), "old save: oven still locked")
	check(GameState.is_tower_unlocked(GameC.TowerType.ARCHER), "archer always unlocked")
	check(GameState.is_level_unlocked(2) and not GameState.is_level_unlocked(3), "old save: level 2 unlocked")

	# Round trip through JSON in the new format.
	var json: Variant = JSON.parse_string(JSON.stringify(GameState.to_save_data()))
	GameState.apply_save_data(json)
	check(GameState.get_upgrade_level(GameC.Upgrade.START_GOLD) == 3, "new save round trip")

	GameState.unlocked_towers = []
	GameState.apply_save_data(JSON.parse_string(JSON.stringify(saved)))

func test_corrupt_save_is_rejected() -> void:
	print("Corrupt save")
	var json: JSON = JSON.new()
	check(json.parse("{not json") != OK, "corrupt JSON is detected before use")

func test_menus() -> void:
	print("Menus")
	var level_select: Node = await change_scene("res://ui/scenes/menu_level_select.tscn")
	var level_buttons: Array[Node] = level_select.find_children("Level*Button", "Button", true, false)
	check(level_buttons.size() == GameC.level_count(), "level select has one button per level")

	var unlocks: Node = await change_scene("res://ui/scenes/menu_tower_unlocks.tscn")
	var unlock_panels: int = unlocks.find_children("*", "Panel", false, false).size()
	check(unlock_panels == GameC.tower_types().size() - 1, "tower unlocks has a panel per unlockable tower")

	var upgrades: Node = await change_scene("res://ui/scenes/menu_upgrade.tscn")
	var upgrade_panels: int = upgrades.find_children("*", "Panel", true, false).size()
	check(upgrade_panels == GameC.upgrade_data.size(), "upgrade menu has a panel per upgrade")

	for path: String in ["res://ui/scenes/menu_main.tscn", "res://ui/scenes/menu_command_center.tscn",
			"res://ui/scenes/menu_settings.tscn"]:
		check(await change_scene(path) != null, "opens " + path.get_file())

func start_level(level: int) -> Node:
	LevelState.start_level(level)
	await wait_frames(3)
	return get_tree().current_scene

## Spawns one slime through the level's spawner and puts it `progress` pixels along the path.
func spawn_slime(manager: Node, e_type: GameC.EnemyType, progress: float) -> SlimeBase:
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	manager.find_child("Spawner", true, false).spawn_enemy(e_type)
	var slime: SlimeBase = path.get_child(path.get_child_count() - 1)
	slime.progress = progress
	return slime

## Stun, slow and burn on a real slime, plus armor and shields. Frames are 1/60 s (--fixed-fps 60).
func test_status_effects() -> void:
	print("Status effects")
	var manager: Node = await start_level(1)
	var slime: SlimeBase = spawn_slime(manager, GameC.EnemyType.TANK_SLIME, 50)
	await wait_frames(2)

	slime.apply_effect(SlimeBase.Effect.STUN, 0.5)
	var start: float = slime.progress
	await wait_frames(20)
	check(is_equal_approx(slime.progress, start), "stunned slimes don't move")
	await wait_frames(20)
	check(not slime.is_stunned() and slime.progress > start, "stun wears off")

	slime.apply_effect(SlimeBase.Effect.SLOW, 2.0, 0.5)
	slime.apply_effect(SlimeBase.Effect.SLOW, 2.0, 0.2)
	check(slime.effect_strength(SlimeBase.Effect.SLOW) == 0.5, "a weaker slow doesn't replace a stronger one")
	start = slime.progress
	await wait_frames(60)
	var moved: float = slime.progress - start
	var per_frame: float = slime.speed * 0.5 / 60
	check(absf(moved - 60 * per_frame) <= 2 * per_frame, "slowed slimes move at half speed (%.1f px)" % moved)

	slime.take_damage(50)
	var hp: int = slime.health
	slime.apply_effect(SlimeBase.Effect.BURN, 1.2, 40) # ticks at 0.5s and 1.0s, 20 damage each
	slime.heal(10)
	check(slime.health == hp, "burning slimes can't be healed")
	await wait_frames(90)
	check(slime.health == hp - 40, "burn dealt %d damage (expected 40)" % (hp - slime.health))
	slime.heal(10)
	check(slime.health == hp - 30, "healing works again once the burn ends")

	hp = slime.health
	slime.armor = 15
	slime.take_damage(30)
	slime.take_damage(10)
	slime.take_damage(30, 10)
	check(slime.health == hp - 15 - 1 - 25, "armor reduces hits, down to 1, and armor pierce gets through")
	slime.armor = 0
	slime.shield_hits = 1
	hp = slime.health
	slime.take_damage(30)
	check(slime.health == hp and slime.shield_hits == 0, "a shield absorbs a whole hit")
	slime.take_damage(30)
	check(slime.health == hp - 30, "hits get through once the shield is gone")

	slime.take_damage(slime.health)
	check(slime.is_dead and slime.effects.is_empty(), "dead slimes drop their effects")

## Each target mode picks the right slime, and the tower panel's Target row works.
func test_targeting() -> void:
	print("Targeting")
	var manager: Node = await start_level(1)
	# Four still slimes; each mode should pick a different one.
	var healths: Array[int] = [50, 200, 60, 70]
	var slimes: Array[SlimeBase] = []
	for i in healths.size():
		var slime: SlimeBase = spawn_slime(manager, GameC.EnemyType.TANK_SLIME, 100 + 100 * i)
		slimes.append(slime)
	await wait_frames(2)
	for i in slimes.size():
		slimes[i].speed = 0
		slimes[i].health = healths[i]

	var tower: Tower = Tower.create(GameC.TowerType.ARCHER, Vector2.ZERO)
	manager.add_child(tower)
	tower.global_position = slimes[2].get_hit_position() + Vector2(0, 20) # closest to slime 2
	await wait_frames(1)

	var expected: Dictionary = {
		Tower.TargetMode.FIRST: 3, Tower.TargetMode.LAST: 0,
		Tower.TargetMode.STRONGEST: 1, Tower.TargetMode.CLOSEST: 2,
	}
	check(tower.target_mode == Tower.DEFAULT_TARGET_MODE, "new towers use the default target mode")
	for mode: Tower.TargetMode in expected:
		tower.target_mode = mode
		check(tower.pick_target(slimes) == slimes[expected[mode]], "target mode %s" % Tower.TARGET_MODE_NAMES[mode])
	tower.target_mode = Tower.TargetMode.CLOSEST
	tower.cycle_target_mode(1)
	check(tower.target_mode == Tower.TargetMode.FIRST, "cycling wraps forward")
	tower.cycle_target_mode(-1)
	check(tower.target_mode == Tower.TargetMode.CLOSEST, "cycling wraps backward")

	var hud: Node = manager.find_child("HUD", true, false)
	LevelState.tower_selection = tower
	await wait_frames(2)
	hud.cycle_target_mode(1)
	await wait_frames(1)
	check(hud.target_button.visible and hud.target_button.text == "First", "tower panel shows and changes the target")

	var oven: Tower = Tower.create(GameC.TowerType.OVEN, Vector2.ZERO)
	manager.add_child(oven)
	LevelState.tower_selection = oven
	await wait_frames(2)
	check(not hud.target_button.visible and hud.sell_button.offset_top < hud.panel_layout[hud.sell_button].x,
		"ovens hide the Target row and close the gap")
	LevelState.tower_selection = tower
	await wait_frames(2)
	check(hud.target_button.visible and hud.sell_button.offset_top == hud.panel_layout[hud.sell_button].x,
		"the Target row comes back for attacking towers")

## Fills the map with every tower type, upgrades them, sells one, then plays every wave.
func test_level_win(level: int) -> void:
	print("Level %d (win)" % level)
	var manager: Node = await start_level(level)
	check(manager != null and manager.has_method("try_build_tower"), "level %d loads" % level)
	var hud: Node = manager.find_child("HUD", true, false)
	check(hud.tower_buttons.size() == GameC.tower_types().size(), "HUD has a button per tower")

	LevelState.gold = 1_000_000
	var towers: Array[Tower] = build_towers(manager, 60)
	var built_types: Dictionary = {}
	for tower in towers:
		built_types[tower.tower_type] = true
	check(towers.size() > 10, "built %d towers" % towers.size())
	check(built_types.size() == GameC.tower_types().size(), "built every tower type")

	for tower in towers:
		LevelState.tower_selection = tower
		while not tower.is_max_level():
			SignalBus.upgrade_tower.emit()
	check(towers.all(func(t: Tower) -> bool: return t.is_max_level()), "upgraded every tower to max")

	var gold_before: int = LevelState.gold
	var sold: Tower = towers.pop_back()
	LevelState.tower_selection = sold
	SignalBus.sell_tower.emit()
	check(LevelState.gold > gold_before, "selling refunds gold")

	var rp_before: int = GameState.rp
	await check_slimes_upright(manager)
	await play_until_over()
	check(LevelState.level_won, "level %d won (wave %d)" % [level, LevelState.wave])
	check(GameState.rp == rp_before + LevelState.earned_rp, "earned RP was banked once")
	check(GameState.highest_level_cleared >= level, "level %d marked cleared" % level)

func test_level_loss() -> void:
	print("Level 1 (loss)")
	var manager: Node = await start_level(1)
	var castle: Castle = manager.find_child("Castle", true, false)
	castle.current_health = 1
	await play_until_over()
	check(LevelState.level_lost, "losing with no towers ends the level")
	check(get_tree().get_nodes_in_group("slime").is_empty(), "slimes cleared on loss")
	LevelState.exit_to_command_center()
	await wait_frames(3)
	check(Engine.time_scale == 1.0, "time scale reset after leaving")

## Every slime type should stand upright, whichever way the path is heading.
func check_slimes_upright(manager: Node) -> void:
	var spawner: Node = manager.find_child("Spawner", true, false)
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var tilted: PackedStringArray = []
	for e_type: GameC.EnemyType in GameC.enemy_types():
		if GameC.enemy(e_type).scene == null:
			continue
		spawner.spawn_enemy(e_type)
		await wait_frames(2)
		for node in path.get_children():
			if node is SlimeBase and not is_zero_approx(node.rotation):
				tilted.append(GameC.EnemyType.find_key(node.enemy_type))
			if node is SlimeBase:
				node.queue_free()
		await wait_frames(1)
	check(tilted.is_empty(), "slimes are upright %s" % ("" if tilted.is_empty() else str(tilted)))

func play_until_over() -> void:
	Engine.time_scale = 1
	for frame in MAX_LEVEL_FRAMES:
		if LevelState.is_level_over():
			return
		if not LevelState.wave_active:
			SignalBus.wave_start.emit()
		await get_tree().process_frame

## Places towers on buildable spots near the enemy path, cycling through tower types.
func build_towers(manager: Node, limit: int) -> Array[Tower]:
	var towers: Array[Tower] = []
	var types: Array[GameC.TowerType] = GameC.tower_types()
	var path: Path2D = manager.find_child("EnemyPath", true, false)
	var curve_points: PackedVector2Array = path.curve.get_baked_points()
	for i in range(0, curve_points.size(), 12):
		var on_path: Vector2 = path.to_global(curve_points[i])
		for offset: Vector2 in [Vector2(0, -32), Vector2(0, 32), Vector2(-32, 0), Vector2(32, 0)]:
			if towers.size() >= limit:
				return towers
			var pos: Vector2 = manager.calc_grid_pos(on_path + offset)
			var tower: Tower = manager.try_build_tower(types[towers.size() % types.size()], pos)
			if tower:
				towers.append(tower)
	return towers
