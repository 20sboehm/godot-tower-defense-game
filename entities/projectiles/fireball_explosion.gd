class_name FireballExplosion
extends Area2D
## Damages every slime it touches. Freed by its animation.

const FLASH_TIME: float = 0.1

var damage: int

@onready var point_light_2d: PointLight2D = $PointLight2D

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	get_tree().create_timer(FLASH_TIME, false).timeout.connect(point_light_2d.queue_free)

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("slime") and area.get_parent().is_targetable():
		area.get_parent().take_damage(damage)

func destroy_self() -> void:
	queue_free()
