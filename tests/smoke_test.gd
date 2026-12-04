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
	print("Loaded save: rp=%d research=%s cleared=%d" % [GameState.rp, GameState.research_levels,
		GameState.highest_level_cleared])
	# Keep this node alive across scene changes.
	get_tree().current_scene = null
	_run.call_deferred()

func _run() -> void:
	test_save_migration()
	test_corrupt_save_is_rejected()

	test_research()

	# Unlock every level and tower, in memory only. No other research, so the stats tests below
	# see the towers' own numbers.
	GameState.highest_level_cleared = GameC.level_count()
	GameState.research_levels = {}
	for t_type in GameC.tower_types():
		GameState.research_levels[String(GameC.TowerType.find_key(t_type)).to_lower()] = 1

	await test_menus()
	await test_wave_flow()
	await test_status_effects()
	await test_targeting()
	await test_paths()
	await test_fast_forward()
	await test_castle_arrows()
	await test_research_rules()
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
	var level_1_rp: int = GameC.level(1).wave_count() * GameC.RP_PER_NEW_WAVE + GameC.level(1).win_rp

	# Version 1 (one key per upgrade): research resets; cleared levels pay their RP instead.
	GameState.apply_save_data({
		"window_mode": 0.0, "resolution": 1.0, "rp": 123.0,
		"start_gold_lvl": 3.0, "castle_health_lvl": 2.0,
		"level_2_unlocked": true, "zap_tower_unlocked": true,
	})
	check(GameState.rp == level_1_rp, "v1 save: RP becomes %d for level 1's waves and win (got %d)" % [level_1_rp, GameState.rp])
	check(GameState.research_levels.is_empty(), "v1 save: research starts empty")
	check(not GameState.is_tower_unlocked(GameC.TowerType.ZAP), "v1 save: old tower unlocks are dropped")
	check(GameState.is_tower_unlocked(GameC.TowerType.ARCHER), "archer is always unlocked")
	check(GameState.is_level_unlocked(2) and not GameState.is_level_unlocked(3), "v1 save: level 2 unlocked")
	check(GameState.best_wave(1) == GameC.level(1).wave_count() and GameState.has_won_level(1),
		"v1 save: level 1 counts as fully cleared and won")

	# Version 2 (upgrade levels and unlock list).
	GameState.apply_save_data({"version": 2, "rp": 900, "upgrade_levels": {"START_GOLD": 4},
		"unlocked_towers": ["FIREBALL"], "highest_level_cleared": 0})
	check(GameState.rp == 0 and not GameState.is_tower_unlocked(GameC.TowerType.FIREBALL),
		"v2 save: old RP and unlocks are dropped")

	# Round trip through JSON in the current format.
	GameState.research_levels = {"fireball": 1, "quick_draw": 2}
	GameState.rp = 7
	GameState.best_waves = {"1": 5}
	var json: Variant = JSON.parse_string(JSON.stringify(GameState.to_save_data()))
	GameState.apply_save_data(json)
	check(GameState.research_level(&"quick_draw") == 2 and GameState.rp == 7 and GameState.best_wave(1) == 5
		and GameState.is_tower_unlocked(GameC.TowerType.FIREBALL),
		"v4 save round trip keeps research, RP and best waves")

	# Version 3 (stars, cheaper research): research is refunded and RP worked out from progress.
	GameState.apply_save_data({"version": 3, "rp": 50, "research_levels": {"fireball": 1},
		"highest_level_cleared": 1, "best_waves": {"1": 8, "2": 4}, "stars": {"1": 3}})
	var v3_rp: int = (GameC.level(1).wave_count() + 4) * GameC.RP_PER_NEW_WAVE + GameC.level(1).win_rp
	check(GameState.research_levels.is_empty() and GameState.rp == v3_rp and GameState.best_wave(2) == 4,
		"v3 save: research refunded, RP becomes %d for its progress (got %d)" % [v3_rp, GameState.rp])
	GameState.apply_save_data({"version": 4, "research_levels": {"archer_range": 2}})
	check(GameState.research_level(&"quick_draw") == 2 and not GameState.research_levels.has("archer_range"),
		"a saved Archer range research carries over as Quick draw")
	GameState.apply_save_data({"version": 4, "rp": 1, "research_levels": {"castle": 1}})
	check(GameState.rp == 5 and not GameState.research_levels.has("castle") and GameState.owns_research(&"castle"),
		"bought Castle arrows are refunded (4 RP) now that they're free")
	GameState.apply_save_data({"version": 4, "best_waves": {"1": 99}})
	check(GameState.best_wave(1) == GameC.level(1).wave_count(), "a saved best wave is capped at the level's wave count")

	GameState.apply_save_data(JSON.parse_string(JSON.stringify(saved)))

## Buying, requirements, levels, refunds, and research changing stats and rules.
func test_research() -> void:
	print("Research")
	var saved: Dictionary = GameState.to_save_data()
	GameState.research_levels = {}
	GameState.rp = 20
	check(GameState.research_level(&"archer") == 1 and GameState.research_level(&"castle") == 1,
		"the Archer and Castle arrows are owned from the start")
	check(not GameState.buy_research(&"beam"), "towers unlock in order: Beam needs Zap first")
	var health_text: String = GameC.research_node(&"castle_health").effect_text(1)
	check(health_text == "Now: 30 HP     Next: 40 HP" and GameC.research_node(&"castle_health").effect_text(4) == "Now: 60 HP (max)",
		"research shows its numbers per level (%s)" % health_text.replace("\n", " / "))
	var speed_text: String = GameC.research_node(&"quick_draw").effect_text(0)
	check(speed_text == "Now: none     Next: +10% attack speed", "stat research shows its bonus (%s)" % speed_text)
	check(not GameState.buy_research(&"headhunter"), "can't buy an upgrade before what it needs")
	check(GameState.buy_research(&"quick_draw") and GameState.rp == 18, "buying spends its RP")
	GameState.buy_research(&"quick_draw")
	GameState.buy_research(&"quick_draw")
	check(GameState.research_level(&"quick_draw") == 3 and GameState.rp == 11, "leveled upgrades cost 2, 3, 4")
	check(not GameState.buy_research(&"quick_draw"), "can't go past the max level")
	var base_cooldown: float = GameC.tower(GameC.TowerType.ARCHER).stats(1, -1)["atk_cooldown"]
	check(is_equal_approx(GameC.research_stats(GameC.TowerType.ARCHER, 1, -1)["atk_cooldown"], base_cooldown / 1.3)
		and GameC.research_stats(GameC.TowerType.ARCHER, 1, -1)["atk_range"] == GameC.tower(GameC.TowerType.ARCHER).stats(1, -1)["atk_range"],
		"Quick draw +30% attack speed shortens the Archer's cooldown, not its range")
	check(not GameState.is_tower_unlocked(GameC.TowerType.FIREBALL), "Fireball starts locked")
	GameState.buy_research(&"fireball")
	check(GameState.is_tower_unlocked(GameC.TowerType.FIREBALL), "buying Fireball unlocks the tower")
	GameState.research_levels["fuller_quiver"] = 1
	check(GameC.research_stats(GameC.TowerType.ARCHER, 4, 1)["arrows"] == 4
		and not GameC.research_stats(GameC.TowerType.ARCHER, 4, 0).has("arrows"),
		"path upgrades only change their own path (Fuller quiver: Volley 4 arrows)")
	GameState.research_levels.erase("fuller_quiver")
	var sell: int = GameC.tower_sell_value(GameC.TowerType.ARCHER, 1, -1)
	GameState.research_levels["salvage"] = 1
	check(sell == 100 and GameC.tower_sell_value(GameC.TowerType.ARCHER, 1, -1) == 160,
		"selling refunds 50%, or 80% with Salvage")
	GameState.research_levels["castle_damage"] = 2
	check(GameC.research_value(&"castle_damage") == 20 and GameC.research_value(&"castle_range") == 90,
		"castle stats come from research values")
	GameState.research_levels.erase("salvage")
	GameState.research_levels.erase("castle_damage")
	GameState.reset_research()
	check(GameState.rp == 20 and GameState.research_levels.is_empty(), "reset refunds every RP spent")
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

	var research: Node = await change_scene("res://ui/scenes/menu_research.tscn")
	var total: int = 0
	for column in GameC.research_columns():
		total += column.nodes.size()
	var research_buttons: Array[Node] = research.find_children("Research_*", "Button", false, false)
	check(research_buttons.size() == total, "research screen has a button per upgrade (%d)" % total)
	var rp_before: int = GameState.rp
	GameState.rp += 3
	research.select(&"quick_draw")
	research.buy_selected()
	check(GameState.research_level(&"quick_draw") == 1 and GameState.rp == rp_before + 1,
		"the research screen buys the selected upgrade")
	GameState.research_levels.erase("quick_draw")
	GameState.rp = rp_before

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
		Tower.TargetMode.FIRST: 3, Tower.TargetMode.WEAKEST: 0,
		Tower.TargetMode.STRONGEST: 1, Tower.TargetMode.CLOSEST: 2,
	}
	check(tower.target_mode == Tower.DEFAULT_TARGET_MODE, "new towers use the default target mode")
	for mode: Tower.TargetMode in expected:
		tower.target_mode = mode
		check(tower.pick_target(slimes) == slimes[expected[mode]], "target mode %s" % Tower.TARGET_MODE_NAMES[mode])
	tower.target_mode = Tower.TargetMode.WEAKEST
	slimes[0].health = 300 # Now slime 2 (60) has the least health, not the slime furthest back
	check(tower.pick_target(slimes) == slimes[2], "Weakest picks by health, not by place on the path")
	slimes[0].health = healths[0]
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
	await wait_frames(1)
	hud.set_previewing(-1) # Hovering Upgrade
	await wait_frames(1)
	var next_range: float = GameC.research_stats(GameC.TowerType.ARCHER, 2, -1)["atk_range"]
	check(is_equal_approx(LevelState.range_preview, next_range) and next_range != archer.tower_range,
		"hovering Upgrade previews the next level's range on the map (%s)" % LevelState.range_preview)
	hud.set_previewing(-2)
	await wait_frames(1)
	check(LevelState.range_preview < 0, "the range preview goes away after hovering")
	SignalBus.upgrade_tower.emit(-1)
	await wait_frames(2)
	check(archer.lvl == 2 and archer.needs_path_choice(), "level 2 is the branch point")
	SignalBus.upgrade_tower.emit(-1)
	check(archer.lvl == 2, "upgrading at the branch point needs a path")
	await wait_frames(1)
	check(not hud.upgrade_button.disabled and hud.next_upgrade_label.text == "Next: choose Sniper or Volley",
		"at the branch point Upgrade works and names both paths")
	hud.upgrade_selected_tower()
	await wait_frames(1)
	var popup: PathChoice = hud.path_choice
	check(popup.visible and archer.lvl == 2, "Upgrade at the branch point opens the path pop-up")
	check(popup.choose_buttons.size() == 2 and popup.choose_buttons[1].text.begins_with("Choose Volley"),
		"the pop-up has a card per path")
	popup.hovered_path = 0
	await wait_frames(1)
	check(is_equal_approx(LevelState.range_preview, GameC.research_stats(GameC.TowerType.ARCHER, 3, 0)["atk_range"]),
		"hovering a path's button previews that path's range (%s)" % LevelState.range_preview)
	popup.hovered_path = -1
	var screen: Vector2 = hud.get_viewport_rect().size
	check(Rect2(Vector2.ZERO, screen).encloses(popup.get_global_rect()), "the pop-up fits on screen (%s)" % popup.get_global_rect())
	var esc: InputEventAction = InputEventAction.new()
	esc.action = "escape"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_frames(2)
	check(not popup.visible and LevelState.tower_selection == archer, "Esc closes the pop-up and keeps the tower selected")
	hud.upgrade_selected_tower()
	await wait_frames(1)
	var gold_before: int = LevelState.gold
	popup.choose(0)
	await wait_frames(2)
	check(archer.lvl == 3 and archer.path == 0 and LevelState.gold == gold_before - 200, "choosing a card buys that path")
	check(not popup.visible, "the pop-up closes after choosing")
	check(archer.target_mode == Tower.TargetMode.STRONGEST, "Sniper switches the target mode to Strongest")
	check(hud.tower_type_label.text == "Sniper Archer", "the panel shows the chosen path")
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
	check(arrows_of(volley).size() == 3, "Volley level 4 fires 3 arrows")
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
	check(damages == [60, 60, 180], "Sniper arrows land through armor, with a power shot every 3rd shot %s" % [damages])
	check(not blocker.is_dead and blocker.health == blocker.max_health, "Sniper arrows pass through slimes in the way")
	check(trail_seen, "Sniper arrows leave a trail")
	await wait_frames(20)
	check(not sniper.targeter.get_children().any(func(n: Node) -> bool: return n is ArrowTrail), "arrow trails fade away")
	sniper.queue_free()
	blocker.queue_free()

	# Fireball: Meteor slows slimes; Inferno burns and leaves a fire patch.
	var boss: SlimeBase = spawn_slime(manager, GameC.EnemyType.SLIME_BOSS_ONE, 400)
	await wait_frames(2)
	boss.speed = 0
	var meteor: FireballExplosion = Fireball.EXPLOSION_SCENE.instantiate()
	meteor.damage = 10
	meteor.blast_radius = 30
	meteor.slow_time = 1.0
	manager.add_child(meteor)
	meteor.global_position = tank.get_hit_position()
	await wait_frames(20)
	check(is_equal_approx(tank.effect_strength(SlimeBase.Effect.SLOW), FireballExplosion.METEOR_SLOW),
		"Meteor slows the slimes it hits")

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
		var archer: Tower = add_tower(manager, GameC.TowerType.ARCHER, slime.get_hit_position() + Vector2(55, 10)) # Inside level 1 range (65)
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

## The castle shoots the slimes closest to it, using the castle research upgrades.
func test_castle_arrows() -> void:
	print("Castle arrows")
	var saved: Dictionary = GameState.research_levels.duplicate()
	check(GameState.owns_research(&"castle"), "Castle arrows are owned from the start")
	var slimes: Array[SlimeBase] = await castle_test_slimes()
	var castle: Castle = get_tree().current_scene.find_child("Castle", true, false)
	await wait_frames(150) # 2.5s: past the first shot (one every 1.67s at the start)
	var hurt: Array = slimes.filter(func(s: SlimeBase) -> bool: return s.health < 1000)
	check(hurt.size() == 1 and hurt[0] == slimes[0], "the castle shoots the slime closest to it")

	GameState.research_levels["castle_arrows"] = GameC.research_node(&"castle_arrows").max_level()
	GameState.research_levels["castle_damage"] = GameC.research_node(&"castle_damage").max_level()
	castle.cooldown_progress = 1000 # Shoot on the next frame
	await wait_frames(1)
	var arrows: Array = castle.targeter.get_children().filter(func(n: Node) -> bool: return n is Arrow)
	check(arrows.size() == 3 and arrows.all(func(a: Arrow) -> bool: return a.damage == 40),
		"castle upgrades add arrows and damage (%d arrows)" % arrows.size())
	GameState.research_levels = saved

## Starts level 1 and puts three sturdy, still green slimes in front of the castle, nearest first.
func castle_test_slimes() -> Array[SlimeBase]:
	var manager: Node = await start_level(1)
	var end: float = manager.find_child("EnemyPath", true, false).curve.get_baked_length()
	var slimes: Array[SlimeBase] = []
	for i in 3:
		slimes.append(spawn_slime(manager, GameC.EnemyType.GREEN_SLIME, end - 40 - 12 * i))
	await wait_frames(2)
	for slime in slimes:
		slime.speed = 0
		slime.max_health = 1000
		slime.health = 1000
	return slimes

## The research upgrades that are rules rather than stat changes, each in a real level.
func test_research_rules() -> void:
	print("Research rules")
	var saved: Dictionary = GameState.research_levels.duplicate()
	for id: String in ["head_start", "head_start", "scorch", "second_wind", "masonry", "interest", "burning_arrows",
			"aftershock", "lingering_weakness", "retained_heat", "forge", "scout"]:
		GameState.research_levels[id] = GameState.research_levels.get(id, 0) + 1
	var manager: Node = await start_level(1)
	check(LevelState.gold == GameC.START_GOLD + 200, "Head start x2: +200 starting gold")
	var hud: Node = manager.find_child("HUD", true, false)
	await wait_frames(2)
	check(hud.wave_enemies.text.contains("Wave 2:") and hud.wave_enemies.text.contains("Wave 3:"),
		"Scout previews the next two waves")

	var tank: SlimeBase = spawn_slime(manager, GameC.EnemyType.TANK_SLIME, 150)
	await wait_frames(2)
	tank.speed = 0
	tank.max_health = 10000
	tank.health = 10000
	tank.apply_effect(SlimeBase.Effect.BURN, 5.0, 1)
	var hp: int = tank.health
	tank.take_damage(10)
	check(hp - tank.health == 12, "Scorch: burning slimes take 20%% more damage (%d)" % (hp - tank.health))
	tank.effects.clear()

	var zap: Tower = add_tower(manager, GameC.TowerType.ZAP, tank.get_hit_position() + Vector2(0, 40), 4, 1)
	await wait_frames(3)
	zap.try_attack()
	await wait_frames(int(zap.stat("stun_time") * 60) + 10)
	check(not tank.is_stunned() and tank.has_effect(SlimeBase.Effect.WEAKENED), "Lingering weakness outlasts the stun")
	zap.queue_free()

	var blasts: Array = []
	var meteor: FireballExplosion = Fireball.EXPLOSION_SCENE.instantiate()
	meteor.damage = 10
	meteor.aftershock = true
	manager.add_child(meteor)
	meteor.global_position = tank.get_hit_position()
	for frame in 45:
		await wait_frames(1)
		for node in manager.get_children():
			if node is FireballExplosion and node not in blasts:
				blasts.append(node)
	check(blasts.size() == 2, "Aftershock: a second blast follows (%d blasts)" % blasts.size())

	var beam: Tower = add_tower(manager, GameC.TowerType.BEAM, tank.get_hit_position() + Vector2(0, 40), 4, 0)
	await wait_frames(3)
	beam.focus_target = null # As if it had just been on another slime...
	beam.focus_time = 2.0
	beam._process(0.0) # ...and now switches to the tank
	check(beam.focus_target == tank and beam.focus_time == 1.0, "Retained heat keeps half the heat when switching")
	beam.queue_free()

	var archer: Tower = add_tower(manager, GameC.TowerType.ARCHER, Vector2(-400, -500))
	var base_range: float = archer.tower_range
	archer.set_warm(1.0)
	check(is_equal_approx(archer.tower_range, base_range * Tower.FORGE_RANGE), "Forge: warmed towers reach further")
	archer.queue_free()

	var castle: Castle = manager.find_child("Castle", true, false)
	var end: float = manager.find_child("EnemyPath", true, false).curve.get_baked_length()
	var near_castle: SlimeBase = spawn_slime(manager, GameC.EnemyType.GREEN_SLIME, end - 40) # Small, so it stays clear of the castle
	await wait_frames(3)
	near_castle.speed = 0
	castle.cooldown_progress = 1000
	await wait_frames(2)
	var arrows: Array = castle.targeter.get_children().filter(func(n: Node) -> bool: return n is Arrow)
	check(not arrows.is_empty() and arrows[0].burn_dps > 0, "Burning arrows: castle arrows carry fire")
	castle.take_damage(5)
	LevelState.gold = 1000
	LevelState.waves_started = 1
	manager.clear_waves()
	check(castle.current_health == castle.max_health - 4, "Masonry repairs 1 HP per wave cleared")
	check(LevelState.gold == 1000 + 50 + GameC.WAVE_CLEAR_GOLD, "Interest: 5% of unspent gold at a wave clear")
	castle.take_damage(1000)
	check(castle.current_health == 1 and castle.second_wind_used and not LevelState.level_lost,
		"Second Wind: the castle survives one fatal hit")
	GameState.research_levels = saved

## Starting the next wave early, paying both waves once the map is clear, and the auto-start timer.
func test_wave_flow() -> void:
	print("Wave flow")
	await start_level(1)
	LevelState.set_time_scale(3)
	var gold: int = LevelState.gold
	SignalBus.wave_start.emit()
	await wait_frames(1)
	check(LevelState.waves_started == 1 and LevelState.spawning and not LevelState.can_start_wave(),
		"wave 1 starts, and the next can't start while it's spawning")
	for frame in 600:
		if not LevelState.spawning:
			break
		await wait_frames(1)
	check(LevelState.wave_active and LevelState.can_start_wave(), "once wave 1 has spawned, wave 2 can start early")
	SignalBus.wave_start.emit()
	await wait_frames(1)
	check(LevelState.waves_started == 2 and LevelState.waves_cleared == 0, "wave 2 starts while wave 1 is still out")
	for frame in 60 * 60:
		if LevelState.waves_cleared == 2 or LevelState.is_level_over():
			break
		await wait_frames(1)
	check(LevelState.waves_cleared == 2 and LevelState.run_best_wave == 2, "both waves count once the map is clear")
	check(LevelState.gold >= gold + 2 * GameC.WAVE_CLEAR_GOLD, "both waves pay their clear gold")
	check(LevelState.break_left > GameC.WAVE_BREAK_TIME - 1, "the break timer starts after a clear")
	LevelState.break_left = 0.05
	await wait_frames(5)
	check(LevelState.waves_started == 3, "the next wave starts by itself when the break runs out")
	LevelState.set_time_scale(1)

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
	var best_before: int = GameState.best_wave(level)
	var won_before: bool = GameState.has_won_level(level)
	await play_until_over()
	await wait_frames(2) # The HUD fills in the end panel
	check(LevelState.level_won, "level %d won (wave %d)" % [level, LevelState.waves_cleared])
	var expected_rp: int = maxi(LevelState.wave_count() - best_before, 0) * GameC.RP_PER_NEW_WAVE \
		+ (0 if won_before else GameC.level(level).win_rp)
	check(LevelState.earned_rp == expected_rp, "RP for new waves and a first win: %d (expected %d)"
		% [LevelState.earned_rp, expected_rp])
	check(GameState.rp == rp_before + LevelState.earned_rp, "earned RP was banked once")
	check(GameState.best_wave(level) == LevelState.wave_count(),
		"best wave is saved (best %d of %d waves)" % [GameState.best_wave(level), LevelState.wave_count()])
	var win_text: String = manager.find_child("HUD", true, false).win_research_points_earned.text
	check(win_text.contains("No RP") if won_before else win_text.contains("First win: +%d RP" % GameC.level(level).win_rp),
		"the win panel explains the RP (%s)" % win_text.replace("\n", " / "))
	check(GameState.highest_level_cleared >= level, "level %d marked cleared" % level)

func test_level_loss() -> void:
	print("Level 1 (loss)")
	var manager: Node = await start_level(1)
	var castle: Castle = manager.find_child("Castle", true, false)
	castle.current_health = 1
	await play_until_over()
	await wait_frames(2)
	check(LevelState.level_lost, "losing with no towers ends the level")
	check(LevelState.earned_rp == 0, "replaying waves you've already cleared pays no RP")
	var loss_text: String = manager.find_child("HUD", true, false).loss_research_points_earned.text
	check(loss_text.begins_with("No "), "the loss panel says why there's no RP (%s)" % loss_text.replace("\n", " / "))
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
