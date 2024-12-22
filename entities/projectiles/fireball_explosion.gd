class_name FireballExplosion
extends Area2D

var level: int
var flash_time: float = 0.10
var flash_over: bool = false

@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D
@onready var point_light_2d: PointLight2D = $PointLight2D

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _process(delta: float) -> void:
	flash_time -= delta
	if flash_time < 0 and not flash_over:
		flash_over = true
		point_light_2d.queue_free()

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("slime") and area.get_parent().is_dead == false:
		var dmg: int = GameC.t_data[GameC.TowerType.FIREBALL]["lvl_data"][level]["stats"]["damage"]
		area.get_parent().take_damage(dmg)

func destroy_self() -> void:
	flash_over = true
	queue_free()
