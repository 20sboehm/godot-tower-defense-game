class_name BeamTower
extends Tower

@onready var beam: Line2D = %Beam
@onready var disable_beam_delay: Timer = $DisableBeamDelay
@onready var glow: PointLight2D = $Glow
@onready var glow_left: PointLight2D = $GlowLeft
@onready var glow_right: PointLight2D = $GlowRight

func _ready() -> void:
	tower_type = GameC.TowerType.BEAM
	initialize_tower()
	set_tower_level(lvl)
	
	disable_beam_delay.timeout.connect(_disable_beam_delay)

func _process(delta: float) -> void:
	cooldown_indicator.value = atk_cooldown_progress / atk_cooldown
	handle_attack_cooldown(delta)
	
	var targets: Array[Area2D] = targeter.get_overlapping_areas()
	targets = targets.filter(
		func(target: Area2D) -> bool: return target.is_in_group("slime") and not target.get_parent().is_dead
	)
	if not targets:
		if disable_beam_delay.is_stopped():
			disable_beam_delay.start()
		return
	
	disable_beam_delay.stop()
	
	var closest_target: Area2D = get_closest_target(targeter.global_position, targets)
	var angle_to_target: float = get_angle_to_closest_target(closest_target)
	
	#var pos: Vector2 = closest_target.global_position - targeter.global_position
	var distance: float = targeter.global_position.distance_to(closest_target.global_position)
	beam.set_target_position_distance_and_angle(distance, angle_to_target)
	beam.visible = true
	
	if attack_ready:
		attack_ready = false
		closest_target.get_parent().take_damage(GameC.t_data[GameC.TowerType.BEAM]["lvl_data"][lvl]["stats"]["damage"])

func set_tower_level(_lvl: int) -> void:
	set_general_tower_level_data(_lvl)
	match (_lvl):
		1:
			beam.set_beam_width(3)
			targeter.position.y = 1
			glow.position.y = 1
		2:
			beam.set_beam_width(4)
			targeter.position.y = -3
			glow.position.y = -3
		3:
			beam.set_beam_width(6)
			targeter.position.y = -5
			glow.position.y = -5
			glow_left.visible = true
			glow_right.visible = true
	glow.energy = 0.5 * _lvl

func _disable_beam_delay() -> void:
	beam.visible = false
