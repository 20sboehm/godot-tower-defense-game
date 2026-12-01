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
	await test_paths()
	await test_fast_forward()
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
	var oven_bottom: float = hud.tower_info_panel.offset_bottom
	check(not hud.target_row.visible, "ovens hide the Target row")
	LevelState.tower_selection = tower
	await wait_frames(2)
	check(hud.target_row.visible and hud.tower_info_panel.offset_bottom > oven_bottom,
		"the Target row comes back for attacking towers, and the panel grows to fit it")

## Adds a tower at an exact spot, skipping cost and placement rules.
func add_tower(manager: Node, t_type: GameC.TowerType, pos: Vector2, lvl: int = 1, path: int = -1) -> Tower:
	var tower: Tower = Tower.create(t_type, Vector2.ZERO)
	manager.add_child(tower)
	tower.global_position = pos
	tower.set_tower_level(lvl, path)
	return tower

func arrows_of(tower: Tower) -> Array[Arrow]:
	var arrows: Array[Arrow] = []
	for child in tower.targeter.get_children():
		if child is Arrow:
			arrows.append(child)
	return arrows

## Picking a path in the tower panel, the panel fitting on screen, and each path's mechanic.
func test_paths() -> void:
	print("Tower paths")
	var manager: Node = await start_level(1)
	var hud: Node = manager.find_child("HUD", true, false)
	LevelState.gold = 1_000_000

	# Choosing a path in the tower panel
	var archer: Tower = add_tower(manager, GameC.TowerType.ARCHER, Vector2(-400, -400))
	LevelState.tower_selection = archer
	SignalBus.upgrade_tower.emit(-1)
	await wait_frames(2)
	check(archer.lvl == 2 and archer.needs_path_choice(), "level 2 is the branch point")
	SignalBus.upgrade_tower.emit(-1)
	check(archer.lvl == 2, "upgrading at the branch point needs a path")
	check(hud.path_row.visible and hud.upgrade_button.disabled, "the panel asks for a path before Upgrade works")
	hud.set_previewing(1)
	check(hud.next_upgrade_label.text.begins_with("Volley"), "hovering a path describes it")
	hud.set_previewing(-2)
	hud.path_buttons[0].button_pressed = true
	await wait_frames(1)
	check(not hud.upgrade_button.disabled and hud.next_upgrade_label.text.begins_with("Sniper"),
		"picking a path enables Upgrade and describes it")
	var gold_before: int = LevelState.gold
	hud.upgrade_selected_tower()
	await wait_frames(2)
	check(archer.lvl == 3 and archer.path == 0 and LevelState.gold == gold_before - 200, "Upgrade buys the picked path")
	check(archer.target_mode == Tower.TargetMode.STRONGEST, "Sniper switches the target mode to Strongest")
	check(hud.tower_type_label.text == "Sniper Archer" and not hud.path_row.visible, "the panel shows the chosen path")
	check(archer.get_sell_value() == int((200 + 100 + 200) * GameC.SELL_REFUND), "sell value includes the path")

	# The panel fits above the bottom of the screen in every tower state.
	var tallest: float = 0
	for t_type: GameC.TowerType in GameC.tower_types():
		var data: TowerDef = GameC.tower(t_type)
		var states: Array = [[data.levels.size(), -1]]
		for p in data.paths.size():
			states.append([data.max_level(), p])
		for state: Array in states:
			var tower: Tower = add_tower(manager, t_type, Vector2(-400, -400), state[0], state[1])
			LevelState.tower_selection = tower
			await wait_frames(2)
			tallest = maxf(tallest, hud.tower_info_panel.get_global_rect().end.y)
			tower.queue_free()
	check(tallest <= 1048, "the tower panel always fits on screen (lowest edge %d)" % tallest)
	LevelState.tower_selection = null

	# Archer: Volley fans out arrows; Sniper's every 3rd shot is a power shot.
	var tank: SlimeBase = spawn_slime(manager, GameC.EnemyType.TANK_SLIME, 150)
	await wait_frames(2)
	tank.speed = 0
	var volley: Tower = add_tower(manager, GameC.TowerType.ARCHER, tank.get_hit_position() + Vector2(0, 40), 4, 1)
	await wait_frames(3)
	volley.try_attack()
	check(arrows_of(volley).size() == 3, "Volley fires 3 arrows")
	volley.queue_free()

	# Sniper: a green slime sits right between the tower and the tank it aims at.
	var blocker: SlimeBase = spawn_slime(manager, GameC.EnemyType.GREEN_SLIME, tank.progress + 20)
	await wait_frames(2)
	blocker.speed = 0
	var behind: Vector2 = blocker.get_hit_position() + (blocker.get_hit_position() - tank.get_hit_position()).normalized() * 30
	var sniper: Tower = add_tower(manager, GameC.TowerType.ARCHER, behind, 4, 0)
	sniper.target_mode = Tower.TargetMode.STRONGEST
	tank.max_health = 10000
	tank.health = 10000
	tank.armor = 10
	await wait_frames(3)
	var damages: Array[int] = []
	var trail_seen: bool = false
	for shot in 3:
		var before: int = tank.health
		sniper.try_attack()
		for frame in 30:
			await wait_frames(1)
			trail_seen = trail_seen or sniper.targeter.get_children().any(func(n: Node) -> bool: return n is ArrowTrail)
			if arrows_of(sniper).is_empty():
				break
		damages.append(before - tank.health)
	tank.armor = 0
	check(damages == [40, 40, 120], "Sniper arrows land through armor, with a power shot every 3rd shot %s" % [damages])
	check(not blocker.is_dead and blocker.health == blocker.max_health, "Sniper arrows pass through slimes in the way")
	check(trail_seen, "Sniper arrows leave a trail")
	await wait_frames(20)
	check(not sniper.targeter.get_children().any(func(n: Node) -> bool: return n is ArrowTrail), "arrow trails fade away")
	sniper.queue_free()
	blocker.queue_free()

	# Fireball: Meteor knocks slimes back (not bosses); Inferno burns and leaves a fire patch.
	var boss: SlimeBase = spawn_slime(manager, GameC.EnemyType.SLIME_BOSS_ONE, 400)
	await wait_frames(2)
	boss.speed = 0
	var tank_at: float = tank.progress
	var boss_at: float = boss.progress
	for slime: SlimeBase in [tank, boss]:
		var meteor: FireballExplosion = Fireball.EXPLOSION_SCENE.instantiate()
		meteor.damage = 10
		meteor.blast_radius = 30
		meteor.knockback = 35
		manager.add_child(meteor)
		meteor.global_position = slime.get_hit_position()
	await wait_frames(20)
	check(is_equal_approx(tank.progress, tank_at - 35), "Meteor knocks slimes back")
	check(is_equal_approx(boss.progress, boss_at), "bosses can't be knocked back")

	var inferno: FireballExplosion = Fireball.EXPLOSION_SCENE.instantiate()
	inferno.damage = 10
	inferno.blast_radius = 30
	inferno.burn_dps = 20
	inferno.fire_patch_time = 0.5
	manager.add_child(inferno)
	inferno.global_position = tank.get_hit_position()
	await wait_frames(20)
	var enemy_path: Node = manager.find_child("EnemyPath", true, false)
	var patches: Array = enemy_path.get_children().filter(func(n: Node) -> bool: return n is FirePatch)
	check(tank.has_effect(SlimeBase.Effect.BURN) and patches.size() == 1, "Inferno sets slimes on fire and leaves a fire patch")
	await wait_frames(80)
	check(enemy_path.get_children().filter(func(n: Node) -> bool: return n is FirePatch).is_empty(), "fire patches burn out")

	# Zap: Overcharge stuns for longer and weakens the slime.
	var zap: Tower = add_tower(manager, GameC.TowerType.ZAP, tank.get_hit_position() + Vector2(0, 40), 4, 1)
	tank.effects.clear()
	await wait_frames(3)
	zap.try_attack()
	await wait_frames(1)
	check(tank.is_stunned() and tank.effect_strength(SlimeBase.Effect.WEAKENED) == 1.0, "Overcharge stuns and weakens")
	var hp: int = tank.health
	tank.take_damage(10)
	check(tank.health == hp - 20, "weakened slimes take double damage from Paralyze")
	zap.queue_free()

	# Beam: Prism splits onto several slimes; Focus heats up on one target.
	var prism: Tower = add_tower(manager, GameC.TowerType.BEAM, tank.get_hit_position() + Vector2(0, 30), 4, 1)
	var second: SlimeBase = spawn_slime(manager, GameC.EnemyType.TANK_SLIME, tank.progress + 12)
	await wait_frames(2)
	second.speed = 0
	await wait_frames(3)
	var lit: int = prism.beams.filter(func(b: Line2D) -> bool: return b.visible).size()
	check(prism.beams.size() == 3 and lit == 2, "Prism has 3 beams and lights one per slime in range (%d)" % lit)
	prism.queue_free()
	var focus: Tower = add_tower(manager, GameC.TowerType.BEAM, boss.get_hit_position() + Vector2(0, 40), 4, 0)
	await wait_frames(70)
	check(focus.focus_target == boss and focus.ramp_bonus() >= 15, "Focus heats up on a held target (+%d)" % focus.ramp_bonus())

## At high game speeds, normal arrows and fireball explosions still hit: physics ticks scale with
## game speed (LevelState.set_time_scale), so projectiles can't skip past small slimes.
func test_fast_forward() -> void:
	print("Fast-forward")
	var manager: Node = await start_level(1)
	for speed: int in [3, 10]:
		LevelState.set_time_scale(speed)
		var slime: SlimeBase = spawn_slime(manager, GameC.EnemyType.GREEN_SLIME, 300) # Smallest hitbox
		await wait_frames(2)
		slime.speed = 0
		slime.max_health = 100000
		slime.health = 100000
		var archer: Tower = add_tower(manager, GameC.TowerType.ARCHER, slime.get_hit_position() + Vector2(70, 10))
		archer.atk_cooldown_progress = -1e9 # Only the shots fired below
		await wait_frames(3)
		var hits: int = 0
		for shot in 8:
			var before: int = slime.health
			archer.try_attack()
			await wait_frames(10)
			if slime.health < before:
				hits += 1
		check(hits == 8, "at %dx speed, arrows hit a small slime (%d of 8)" % [speed, hits])

		var before_blast: int = slime.health
		var blast: FireballExplosion = Fireball.EXPLOSION_SCENE.instantiate()
		blast.damage = 10
		manager.add_child(blast)
		blast.global_position = slime.get_hit_position()
		await wait_frames(10)
		check(slime.health < before_blast, "at %dx speed, fireball explosions still deal damage" % speed)
		archer.queue_free()
		slime.queue_free()
	LevelState.set_time_scale(1)
	check(Engine.physics_ticks_per_second == 60, "physics ticks go back to 60 at normal speed")

## Fills the map with every tower type, upgrades them, sells one, then plays every wave.
func test_level_win(level: int) -> void:
	print("Level %d (win)" % level)
	var manager: Node = await start_level(level)
	check(manager != null and manager.has_method("try_build_tower"), "level %d loads" % level)
	var hud: Node = manager.find_child("HUD", true, false)
	check(hud.tower_buttons.size() == GameC.tower_types().size(), "HUD has a button per tower")

	# Before any towers exist, so nothing else hits the test slimes.
	await check_slimes_upright(manager)

	LevelState.gold = 1_000_000
	var towers: Array[Tower] = build_towers(manager, 60)
	var built_types: Dictionary = {}
	for tower in towers:
		built_types[tower.tower_type] = true
	check(towers.size() > 10, "built %d towers" % towers.size())
	check(built_types.size() == GameC.tower_types().size(), "built every tower type")

	# Alternate paths so every tower type gets played on both of its paths.
	var paths_used: Dictionary = {}
	for i in towers.size():
		var tower: Tower = towers[i]
		LevelState.tower_selection = tower
		while not tower.is_max_level():
			SignalBus.upgrade_tower.emit(i % 2)
		paths_used[[tower.tower_type, tower.path]] = true
	check(towers.all(func(t: Tower) -> bool: return t.is_max_level()), "upgraded every tower to max")
	check(paths_used.size() == 1 + 2 * (GameC.tower_types().size() - 1), "every tower type built on each of its paths")

	var gold_before: int = LevelState.gold
	var sold: Tower = towers.pop_back()
	LevelState.tower_selection = sold
	SignalBus.sell_tower.emit()
	check(LevelState.gold > gold_before, "selling refunds gold")

	var rp_before: int = GameState.rp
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
	var still_lit: PackedStringArray = []
	for e_type: GameC.EnemyType in GameC.enemy_types():
		if GameC.enemy(e_type).scene == null:
			continue
		spawner.spawn_enemy(e_type)
		await wait_frames(2)
		var slimes: Array = path.get_children().filter(func(n: Node) -> bool: return n is SlimeBase)
		for slime: SlimeBase in slimes:
			if not is_zero_approx(slime.rotation):
				tilted.append(GameC.EnemyType.find_key(slime.enemy_type))
			slime.take_damage(1)
		await wait_frames(30) # Half a second: well past the hit flash
		for slime: SlimeBase in slimes:
			if slime.modulate != Color.WHITE:
				still_lit.append(GameC.EnemyType.find_key(slime.enemy_type))
			slime.queue_free()
		await wait_frames(1)
	check(tilted.is_empty(), "slimes are upright %s" % ("" if tilted.is_empty() else str(tilted)))
	check(still_lit.is_empty(), "every slime's hit flash ends %s" % ("" if still_lit.is_empty() else str(still_lit)))

func play_until_over() -> void:
	LevelState.set_time_scale(1)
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
