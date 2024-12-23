class_name OvenTower
extends Tower

var towers_to_warm: Array[Node2D] = []
var flip: int = 1

@onready var glow: PointLight2D = $Glow

func _ready() -> void:
	tower_type = GameC.TowerType.OVEN
	initialize_tower()
	set_tower_level(lvl)
	ice_immune = true
	warm_immune = true
	
	targeter.body_entered.connect(_on_body_entered)
	targeter.body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	flip = flip * -1
	targeter.position.x += flip # Wiggle Area2D back and forth to get it to keep checking collision
	
	cooldown_indicator.value = atk_cooldown_progress / atk_cooldown
	handle_attack_cooldown(delta)
	
	if not attack_ready:
		return
	
	# Adjusting the scale of the glow to fill the range of the oven. 50 is the tower range at which the 
	# glow size is the perfect size at 1.0 scale.
	var glow_size: float = float(GameC.t_data[GameC.TowerType.OVEN]["lvl_data"][lvl]["stats"]["atk_range"]) / 50.0
	
	#var expanded_scale: Vector2 = Vector2(1.0, 1.0)
	var expanded_scale: Vector2 = Vector2(glow_size, glow_size)
	var base_scale: Vector2 = Vector2(0.25, 0.25)
	
	var tween: Tween = get_tree().create_tween()
	tween.tween_property(glow, "scale", expanded_scale, 1.0)
	tween.tween_property(glow, "scale", base_scale, 1.0)
	
	for tower in towers_to_warm:
		if tower != self:
			tower.set_warm()
	
	attack_ready = false

func set_tower_level(_lvl: int) -> void:
	set_general_tower_level_data(_lvl)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("tower"):
		towers_to_warm.append(body)
#
func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("tower"):
		towers_to_warm.erase(body)
