class_name BeamTower
extends Tower
## Holds a beam on its target (by target mode) and damages it every cooldown tick.

## Per level: beam width and the beam's start height (the sprite gets taller each level).
const LEVEL_VISUALS: Dictionary = {
	1: {"width": 3, "y": 1},
	2: {"width": 4, "y": -3},
	3: {"width": 6, "y": -5},
}

@onready var beam: Line2D = %Beam
@onready var glow: PointLight2D = $Glow
@onready var glow_left: PointLight2D = $GlowLeft
@onready var glow_right: PointLight2D = $GlowRight

func _init() -> void:
	tower_type = GameC.TowerType.BEAM

func _process(delta: float) -> void:
	var ready_to_hit: bool = tick_cooldown(delta)

	# The beam only exists while it's on a target, so it always ends on the slime it's hurting.
	var target: SlimeBase = get_target()
	beam.visible = target != null
	if target == null:
		return

	beam.set_target_position_distance_and_angle(
		targeter.global_position.distance_to(target.get_hit_position()), angle_to(target))

	if ready_to_hit:
		target.take_damage(stat("damage"))
		atk_cooldown_progress = 0

func set_tower_level(new_lvl: int) -> void:
	super(new_lvl)
	var visuals: Dictionary = LEVEL_VISUALS[lvl]
	beam.set_beam_width(visuals["width"])
	targeter.position.y = visuals["y"]
	glow.position.y = visuals["y"]
	glow_left.visible = lvl >= 3
	glow_right.visible = lvl >= 3
	glow.energy = glow_energy()
