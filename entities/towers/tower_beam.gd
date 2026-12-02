class_name BeamTower
extends Tower
## Holds a beam on its target (by target mode) and damages it every cooldown tick.
## Focus: damage ramps up by `ramp_per_sec` (up to `ramp_max`) while the beam stays on the
## same slime. Prism: `beams` beams on different slimes.

const BEAM_SCENE: PackedScene = preload("res://entities/projectiles/scenes/beam.tscn")
## Per level: beam width and the beam's start height (the sprite gets taller each level).
const LEVEL_VISUALS: Dictionary = {
	1: {"width": 3, "y": 1},
	2: {"width": 4, "y": -3},
	3: {"width": 5, "y": -5},
	4: {"width": 6, "y": -5},
}
const RAMP_PER_PIXEL: int = 10 # A fully heated Focus beam gets 1px wider per this much bonus

var beams: Array[Line2D] = []
var focus_target: SlimeBase = null
var focus_time: float = 0 # Seconds the beam has held focus_target

@onready var glow: PointLight2D = $Glow
@onready var glow_left: PointLight2D = $GlowLeft
@onready var glow_right: PointLight2D = $GlowRight

func _init() -> void:
	tower_type = GameC.TowerType.BEAM

func _ready() -> void:
	beams.append(%Beam)
	super()

func _process(delta: float) -> void:
	var ready_to_hit: bool = tick_cooldown(delta)
	var targets: Array[SlimeBase] = pick_targets(get_enemies_in_range(), beams.size())

	var main: SlimeBase = targets[0] if not targets.is_empty() else null
	if main != focus_target:
		focus_target = main
		var keeps_heat: bool = path == 0 and main != null and GameState.owns_research(&"retained_heat")
		focus_time = focus_time * 0.5 if keeps_heat else 0.0
	elif main != null:
		focus_time += delta
	var bonus: int = ramp_bonus()

	# Beams only exist while on a target, so each one ends on the slime it's hurting.
	for i in beams.size():
		var beam: Line2D = beams[i]
		beam.visible = i < targets.size()
		if beam.visible:
			beam.set_target_position_distance_and_angle(
				targeter.global_position.distance_to(targets[i].get_hit_position()), angle_to(targets[i]))
	beams[0].set_beam_width(LEVEL_VISUALS[lvl]["width"] + floori(bonus / float(RAMP_PER_PIXEL)))

	if ready_to_hit and main != null:
		var damage: int = stat("damage")
		main.take_damage(damage + bonus)
		for i in range(1, targets.size()):
			targets[i].take_damage(damage)
		atk_cooldown_progress = 0

## Focus bonus damage for the current hold time.
func ramp_bonus() -> int:
	return mini(int(stat("ramp_per_sec", 0) * focus_time), stat("ramp_max", 0))

func set_tower_level(new_lvl: int, new_path: int = path) -> void:
	super(new_lvl, new_path)
	var visuals: Dictionary = LEVEL_VISUALS[lvl]
	# One Line2D per beam (Prism has several).
	var count: int = stat("beams", 1)
	while beams.size() < count:
		var extra: Line2D = BEAM_SCENE.instantiate()
		targeter.add_child(extra)
		beams.append(extra)
	for beam: Line2D in beams:
		beam.set_beam_width(visuals["width"])
	targeter.position.y = visuals["y"]
	glow.position.y = visuals["y"]
	# Side glows sit on Prism's side crystals.
	glow_left.visible = lvl >= 3 and path == 1
	glow_right.visible = lvl >= 3 and path == 1
	glow.energy = glow_energy()
