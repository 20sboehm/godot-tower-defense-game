extends Line2D
## The beam tower's laser. Point 0 sits on the tower; point 1 is moved onto the target.

@onready var end_particles: CPUParticles2D = $EndParticles

func set_target_position_distance_and_angle(distance: float, angle: float) -> void:
	points[1] = Vector2(distance, 0)
	end_particles.position = Vector2(distance, 0)
	rotation = angle

func set_beam_width(beam_width: int) -> void:
	width = beam_width
