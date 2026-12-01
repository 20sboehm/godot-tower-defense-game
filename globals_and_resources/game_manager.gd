extends Node2D
## Runs a level: tower placement, selection, upgrades and selling, wave flow, rewards and the end of the level.
## Attached to the root node of each level scene.

const GRID_SIZE: int = 16
const RANGE_COLOR: Color = Color(1, 1, 1, 0.15)
const GRID_COLOR: Color = Color(1, 1, 1, 0.1)
const VALID_COLOR: Color = Color(0, 1, 0, 0.2)
const INVALID_COLOR: Color = Color(1, 0, 0, 0.2)
const TOWER_COLLISION_MASK: int = 2

## The tower type being placed, or NONE.
var selected_tower_blueprint: GameC.TowerType = GameC.TowerType.NONE:
	set(new_selection):
		selected_tower_blueprint = new_selection
		LevelState.is_building = new_selection != GameC.TowerType.NONE
		icon.visible = LevelState.is_building
		if LevelState.is_building:
			var texture: Texture2D = GameC.tower(new_selection).sprite
			icon.texture = texture
			icon.hframes = roundi(float(texture.get_width()) / texture.get_height()) # One square frame per level
			icon.position = calc_grid_pos(get_global_mouse_position())

var icon: Sprite2D
var done_spawning: bool = false

@onready var spawner: Node2D = $Spawner
@onready var tile_map: TileMap = $TileMap

func _ready() -> void:
	icon = Sprite2D.new()
	icon.modulate = Color(1, 1, 1, 0.8)
	icon.z_index = -5
	icon.visible = false
	add_child(icon)

	SignalBus.wave_start.connect(_on_wave_start)
	SignalBus.enemy_killed.connect(_on_enemy_killed)
	SignalBus.update_building_selection.connect(_on_update_building_selection)
	SignalBus.click_tower.connect(_on_tower_clicked)
	SignalBus.upgrade_tower.connect(_on_upgrade_tower)
	SignalBus.sell_tower.connect(_on_sell_tower)
	SignalBus.done_spawning.connect(func() -> void: done_spawning = true)
	SignalBus.castle_destroyed.connect(end_level.bind(false))
	get_tree().node_added.connect(_on_node_added)

## Dims every light that appears on this map (fireballs, explosions, heals...) by its light_scale.
## Tower glows set their own scaled energy when they level up.
func _on_node_added(node: Node) -> void:
	if node is PointLight2D:
		node.energy *= LevelState.light_scale

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		selected_tower_blueprint = GameC.TowerType.NONE
		LevelState.tower_selection = null
		get_viewport().set_input_as_handled()
		return

	if LevelState.paused or not event.is_action_pressed("left_mouse"):
		return

	if selected_tower_blueprint == GameC.TowerType.NONE:
		LevelState.tower_selection = null
		return

	var tower_pos: Vector2 = calc_grid_pos(get_global_mouse_position())
	if try_build_tower(selected_tower_blueprint, tower_pos) != null:
		get_viewport().set_input_as_handled()

## Builds a tower if it's affordable and the spot is free. Returns the tower, or null.
func try_build_tower(t_type: GameC.TowerType, tower_pos: Vector2) -> Tower:
	var cost: int = GameC.tower(t_type).cost
	if LevelState.gold < cost or not is_buildable(tower_pos):
		return null

	LevelState.gold -= cost
	var new_tower: Tower = Tower.create(t_type, tower_pos)
	add_child(new_tower)

	selected_tower_blueprint = GameC.TowerType.NONE
	LevelState.tower_selection = new_tower
	return new_tower

func _process(_delta: float) -> void:
	if LevelState.is_building:
		icon.position = calc_grid_pos(get_global_mouse_position())

	if done_spawning and get_tree().get_nodes_in_group("slime").is_empty():
		done_spawning = false
		wave_over()

	queue_redraw()

func _draw() -> void:
	var selection: Tower = LevelState.tower_selection
	if is_instance_valid(selection):
		draw_circle(selection.global_position, selection.tower_range, RANGE_COLOR)

	if not LevelState.is_building:
		return

	var pos: Vector2 = calc_grid_pos(get_global_mouse_position())
	draw_circle(pos, GameC.tower(selected_tower_blueprint).stats(1, -1)["atk_range"], RANGE_COLOR)

	# A 4x4 grid around the cursor, with the tower's 2x2 footprint colored by whether it's buildable.
	for i in range(-1, 2):
		var offset: float = i * GRID_SIZE
		draw_line(pos + Vector2(offset, -2 * GRID_SIZE), pos + Vector2(offset, 2 * GRID_SIZE), GRID_COLOR, 1)
		draw_line(pos + Vector2(-2 * GRID_SIZE, offset), pos + Vector2(2 * GRID_SIZE, offset), GRID_COLOR, 1)
	for corner in footprint_cells(pos):
		var color: Color = VALID_COLOR if is_cell_buildable(corner) else INVALID_COLOR
		var top_left: Vector2 = corner - Vector2(GRID_SIZE, GRID_SIZE) / 2
		draw_rect(Rect2(top_left, Vector2(GRID_SIZE, GRID_SIZE)), color)

## ---------------------------------
## ---------- PLACEMENT ----------
## ---------------------------------

func calc_grid_pos(pos: Vector2) -> Vector2:
	return Vector2(snappedi(int(pos.x), GRID_SIZE), snappedi(int(pos.y), GRID_SIZE))

## Centers of the four grid cells a tower placed at `pos` covers.
func footprint_cells(pos: Vector2) -> Array[Vector2]:
	var half: float = GRID_SIZE / 2.0
	return [pos + Vector2(half, -half), pos + Vector2(-half, -half),
		pos + Vector2(-half, half), pos + Vector2(half, half)]

func is_cell_buildable(cell_center: Vector2) -> bool:
	if not tile_map.is_buildable(cell_center):
		return false
	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	query.collision_mask = TOWER_COLLISION_MASK
	query.position = cell_center
	return get_world_2d().direct_space_state.intersect_point(query).is_empty()

func is_buildable(pos: Vector2) -> bool:
	return footprint_cells(pos).all(is_cell_buildable)

## -----------------------------
## ---------- WAVES ----------
## -----------------------------

func _on_wave_start() -> void:
	if LevelState.wave_active or LevelState.is_level_over() or LevelState.paused:
		return
	LevelState.wave_active = true
	spawner.start_wave()

func wave_over() -> void:
	LevelState.wave_active = false
	if LevelState.is_level_over():
		return
	LevelState.gold += GameC.upgrade_value(GameC.Upgrade.WAVE_CLEAR_AWARD)

	if LevelState.wave >= GameC.level(LevelState.level).wave_count():
		end_level(true)
	else:
		LevelState.wave += 1

func end_level(won: bool) -> void:
	if LevelState.is_level_over():
		return
	LevelState.set_time_scale(1)
	LevelState.wave_active = false
	if won:
		LevelState.level_won = true
		GameState.mark_level_cleared(LevelState.level)
	else:
		LevelState.level_lost = true
		for hitbox in get_tree().get_nodes_in_group("slime"):
			hitbox.get_parent().queue_free()
	GameState.add_rp(LevelState.earned_rp)

func _on_enemy_killed(enemy: GameC.EnemyType) -> void:
	var kill_award_mult: float = GameC.upgrade_value(GameC.Upgrade.ENEMY_KILL_AWARD_MULTIPLIER)
	LevelState.gold += int(GameC.enemy(enemy).gold_award * kill_award_mult)
	LevelState.earned_rp += GameC.enemy(enemy).rp_award

## ---------------------------------------
## ---------- SELECTION / UPGRADES ----------
## ---------------------------------------

func _on_update_building_selection(t_type: GameC.TowerType) -> void:
	if LevelState.paused or not GameState.is_tower_unlocked(t_type):
		return
	LevelState.tower_selection = null
	# Pressing the same tower again cancels placement.
	selected_tower_blueprint = GameC.TowerType.NONE if selected_tower_blueprint == t_type else t_type

func _on_tower_clicked(tower: Tower) -> void:
	if LevelState.paused or LevelState.is_building:
		return
	LevelState.tower_selection = tower

func _on_upgrade_tower(path: int) -> void:
	var tower: Tower = LevelState.tower_selection
	if tower == null or LevelState.paused or tower.is_max_level():
		return
	if tower.needs_path_choice() and path < 0:
		return # The tower panel asks for a path first.
	var cost: int = tower.get_upgrade_cost()
	if LevelState.gold < cost:
		return
	LevelState.gold -= cost
	tower.upgrade(path)

func _on_sell_tower() -> void:
	var tower: Tower = LevelState.tower_selection
	if tower == null or LevelState.paused:
		return
	LevelState.gold += tower.get_sell_value()
	LevelState.tower_selection = null
	tower.queue_free()

## -----------------------------
## ---------- DEBUG ----------
## -----------------------------

## Prints the gold you'd have at the start of each wave without spending any.
func debug_print_gold_per_wave() -> void:
	var gold: int = LevelState.gold
	var level: LevelDef = GameC.level(LevelState.level)
	for wave in range(1, level.wave_count() + 1):
		print("Wave %d: %d gold" % [wave, gold])
		gold += GameC.upgrade_value(GameC.Upgrade.WAVE_CLEAR_AWARD)
		for phase: SpawnPhase in level.wave_phases(wave):
			gold += phase.count * GameC.enemy(phase.enemy_type).gold_award

## Prints the total slime HP in each wave.
func debug_print_hp_per_wave() -> void:
	var level: LevelDef = GameC.level(LevelState.level)
	for wave in range(1, level.wave_count() + 1):
		var hp_sum: int = 0
		for phase: SpawnPhase in level.wave_phases(wave):
			hp_sum += phase.count * GameC.enemy(phase.enemy_type).hp
		print("Wave %d: %d HP" % [wave, hp_sum])
