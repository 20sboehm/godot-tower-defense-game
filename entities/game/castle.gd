class_name Castle
extends Area2D
## The player's base at the end of the path. Slimes that reach it deal damage.

var max_health: int
var current_health: int

@onready var health_bar: ProgressBar = $HealthBar

func _ready() -> void:
	BarStyle.apply_health(health_bar, BarStyle.CASTLE_FILL)
	max_health = GameC.upgrade_value(GameC.Upgrade.CASTLE_HEALTH)
	current_health = max_health
	health_bar.max_value = max_health
	health_bar.value = max_health
	health_bar.visible = false

func take_damage(dmg: int) -> void:
	if current_health <= 0:
		return
	current_health -= dmg
	health_bar.value = current_health
	health_bar.visible = true
	if current_health <= 0:
		SignalBus.castle_destroyed.emit()
		queue_free()
