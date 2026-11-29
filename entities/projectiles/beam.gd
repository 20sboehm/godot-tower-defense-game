extends Line2D
## The beam tower's laser. Point 0 sits on the tower; point 1 is moved onto the target.
## Where it hits, a flickering flare and a spray of sparks mark the contact point.

const SPARK: Texture2D = preload("res://entities/projectiles/beam_spark.png")
const FLARE: Texture2D = preload("res://entities/projectiles/beam_flare.png")

var flare: Sprite2D
var flicker_time: float = 0

@onready var start_particles: CPUParticles2D = $StartParticles
@onready var end_particles: CPUParticles2D = $EndParticles

func _ready() -> void:
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(0.25, 0.55, 0.9, 0))
	ramp.add_point(0.4, Color(0.5, 0.75, 0.97, 1))

	# Sparks spray back toward the tower from the contact point.
	end_particles.texture = SPARK
	end_particles.modulate = Color.WHITE
	end_particles.amount = 10
	end_particles.lifetime = 0.25
	end_particles.spread = 55
	end_particles.initial_velocity_min = 25
	end_particles.initial_velocity_max = 55
	end_particles.damping_min = 60
	end_particles.damping_max = 90
	end_particles.scale_amount_curve = null
	end_particles.scale_amount_min = 0.7
	end_particles.scale_amount_max = 1.0
	end_particles.color_ramp = ramp

	start_particles.texture = SPARK
	start_particles.modulate = Color.WHITE
	start_particles.amount = 4
	start_particles.scale_amount_curve = null
	start_particles.scale_amount_min = 0.5
	start_particles.scale_amount_max = 0.7
	start_particles.color_ramp = ramp

	flare = Sprite2D.new()
	flare.texture = FLARE
	add_child(flare)

func _process(delta: float) -> void:
	# Flicker the flare so the contact point reads as energy, not a static dot.
	flicker_time += delta
	var pulse: float = 0.85 + 0.25 * sin(flicker_time * 40.0)
	flare.scale = Vector2(pulse, pulse)
	flare.rotation = -rotation + (PI / 4 if int(flicker_time * 20) % 2 == 0 else 0.0)

func set_target_position_distance_and_angle(distance: float, angle: float) -> void:
	# set_point_position, not points[1] = ...: indexing `points` edits a copy of the array.
	set_point_position(1, Vector2(distance, 0))
	end_particles.position = Vector2(distance, 0)
	flare.position = Vector2(distance, 0)
	rotation = angle

func set_beam_width(beam_width: int) -> void:
	width = beam_width
