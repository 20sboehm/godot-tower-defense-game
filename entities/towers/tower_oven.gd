class_name OvenTower
extends Tower

var towers_to_warm: Array[Node2D] = []
var flip: int = 1

@onready var glow: PointLight2D = $Glow
@onready var warmth_delay: Timer = $WarmthDelay
@onready var test_area: Area2D = $TestArea

func _ready() -> void:
	tower_type = GameC.TowerType.OVEN
	initialize_tower()
	set_tower_level(lvl)
	ice_immune = true
	
	warmth_delay.timeout.connect(_warm_target)
	#targeter.body_entered.connect(_on_body_entered)
	#targeter.body_exited.connect(_on_body_exited)
	
	test_area.body_entered.connect(_on_test_body_entered)
	test_area.body_exited.connect(_on_test_body_exited)
	
	#targeter.monitoring

func _process(delta: float) -> void:
	flip = flip * -1
	test_area.position.x += flip
	
	cooldown_indicator.value = atk_cooldown_progress / atk_cooldown
	handle_attack_cooldown(delta)
	
	if not attack_ready:
		return
	
	var expanded_scale: Vector2 = Vector2(1.0, 1.0)
	var base_scale: Vector2 = Vector2(0.25, 0.25)
	
	var tween: Tween = get_tree().create_tween()
	tween.tween_property(glow, "scale", expanded_scale, 1.0)
	tween.tween_property(glow, "scale", base_scale, 1.0)
	
	warmth_delay.start()
	
	attack_ready = false

func set_tower_level(_lvl: int) -> void:
	set_general_tower_level_data(_lvl)

func _warm_target() -> void:
	print(towers_to_warm)
	
	#GameC.t_data[GameC.TowerType.OVEN]["lvl_data"][lvl]["stats"]["atk_range"]
	
	#var warm_targets: Array[Node2D] = targeter.get_overlapping_bodies()
	#print(warm_targets)
	#warm_targets = warm_targets.filter(
		#func(target: Node2D) -> bool: return target.is_in_group("tower") and target != self
	#)
	#print("filtered warm targets: " + str(warm_targets))
	
	#for target in warm_targets:
		## TODO: set the warm length based on the tower level
		#target.set_warm()
	
	for tower in towers_to_warm:
		# TODO: set the warm length based on the tower level
		if tower != self:
			tower.set_warm()

#func _on_body_entered(body: Node2D) -> void:
	#print("body entered!")
	#towers_to_warm.append(body)
#
#func _on_body_exited(body: Node2D) -> void:
	#print("body exited!")
	#towers_to_warm.erase(body)

func _on_test_body_entered(body: Node2D) -> void:
	print("body entered!")
	towers_to_warm.append(body)

func _on_test_body_exited(body: Node2D) -> void:
	print("body exited!")
	towers_to_warm.erase(body)



	#if not attack_ready:
		#return
	#
	#var targets: Array[Node2D] = tower_targeter.get_overlapping_bodies()
	#targets = targets.filter(
		#func(target: Node2D) -> bool: return target.is_in_group("tower") and not target.is_iced and not target.ice_immune
	#)
	#if not targets:
		#return
