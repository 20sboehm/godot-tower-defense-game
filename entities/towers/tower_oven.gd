class_name OvenTower
extends Tower
## Sends out heat waves that speed up nearby towers and remove ice.

## Roughly half a tower's click box, so towers touching the edge of the range get warmed.
const TOWER_RADIUS: float = 12
## Tower range at which the glow texture is exactly the heat wave's size at scale 1.0.
const GLOW_BASE_RANGE: float = 50
const GLOW_REST_SCALE: Vector2 = Vector2(0.25, 0.25)

@onready var glow: PointLight2D = $Glow

func _init() -> void:
	tower_type = GameC.TowerType.OVEN
	ice_immune = true
	warm_immune = true
	uses_targeting = false

func try_attack() -> bool:
	var wave_scale: float = tower_range / GLOW_BASE_RANGE
	var tween: Tween = create_tween()
	tween.tween_property(glow, "scale", Vector2(wave_scale, wave_scale), 1.0)
	tween.tween_property(glow, "scale", GLOW_REST_SCALE, 1.0)
	
	for tower: Tower in get_tree().get_nodes_in_group("tower"):
		if tower != self and global_position.distance_to(tower.global_position) <= tower_range + TOWER_RADIUS:
			tower.set_warm(stat("boost_length"))
	return true
