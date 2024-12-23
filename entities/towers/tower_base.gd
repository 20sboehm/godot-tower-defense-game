class_name Tower
extends StaticBody2D

var lvl: int = 1 # Level
var attack_ready: bool = false:
	set(val):
		attack_ready = val
		if not val:
			atk_cooldown_progress = 0
var is_iced: bool = false
var is_warm: bool = false
var ice_immune: bool = false
var warm_immune: bool = false
var tower_type: GameC.TowerType
var tower_range: float
var atk_cooldown: float # Attack cooldown
var atk_cooldown_progress: float = 0

@onready var targeter: Area2D = $Targeter
@onready var ice_timer: Timer = $IceTimer
@onready var warm_timer: Timer = $WarmTimer
@onready var collision_shape: CollisionShape2D = $Targeter/CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var cooldown_indicator: TextureProgressBar = $TextureProgressBar

static func create(_tower_type: GameC.TowerType, pos: Vector2) -> Tower:
	var tower: Tower = load(GameC.tower_scene_dirs[_tower_type]).instantiate()
	
	tower.position = pos
	return tower

func _input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	if event.is_action_pressed("left_mouse"):
		SignalBus.click_tower.emit(self)

func initialize_tower() -> void:
	add_to_group("tower")
	collision_shape.shape.radius = tower_range
	input_pickable = true
	
	ice_timer.timeout.connect(_on_ice_timer_timeout)
	warm_timer.timeout.connect(_on_warm_timer_timeout)

func handle_attack_cooldown(delta: float) -> void:
	if attack_ready:
		return
	
	var progress_scalar: float = 1
	if is_iced:
		progress_scalar = 0.5
	elif is_warm:
		progress_scalar = 1.5
	
	if atk_cooldown_progress < atk_cooldown:
		atk_cooldown_progress += progress_scalar * delta
	else:
		attack_ready = true

func get_closest_target(pos: Vector2, targets: Array[Area2D]) -> Area2D:
	var min_distance: float = 9999
	var closest_target_index: int = -1
	for target_index in targets.size():
		var distance: float = pos.distance_to(targets[target_index].global_position)
		if distance < min_distance:
			min_distance = distance
			closest_target_index = target_index
	return targets[closest_target_index]

func get_angle_to_closest_target(closest_target: Area2D) -> float:
	var enemy_position: Vector2 = closest_target.global_position
	var angle_in_rads: float = targeter.global_position.angle_to_point(enemy_position)
	
	return angle_in_rads

func set_general_tower_level_data(_lvl: int) -> void:
	lvl = _lvl
	tower_range = GameC.t_data[tower_type]["lvl_data"][lvl]["stats"]["atk_range"]
	atk_cooldown = GameC.t_data[tower_type]["lvl_data"][lvl]["stats"]["atk_cooldown"]
	collision_shape.shape.radius = tower_range
	sprite.frame = _lvl - 1
	if not attack_ready:
		atk_cooldown_progress = 0

func set_iced() -> void:
	if is_iced or is_warm or ice_immune:
		return
	
	is_iced = true
	modulate = Color(1, 2.3, 2.3)
	cooldown_indicator.tint_progress = Color("#00ffff")
	ice_timer.start()

func set_warm() -> void:
	if is_warm or warm_immune:
		return
	
	is_iced = false
	ice_timer.stop()
	is_warm = true
	#modulate = Color(1.5, 1.0, 1.0)
	modulate = Color(1.0, 1.0, 1.0)
	cooldown_indicator.tint_progress = Color("#EE3D0B")
	warm_timer.start()

func _on_ice_timer_timeout() -> void:
	is_iced = false
	modulate = Color(1, 1, 1)
	cooldown_indicator.tint_progress = Color("#00c103")

func _on_warm_timer_timeout() -> void:
	is_warm = false
	modulate = Color(1, 1, 1)
	cooldown_indicator.tint_progress = Color("#00c103")
