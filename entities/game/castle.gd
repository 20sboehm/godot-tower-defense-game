extends Area2D

var max_health: int
var current_health: int

@onready var health_bar: ProgressBar = $HealthBar

func _ready() -> void:
	var t_health_data: Dictionary = GameC.upgrade_data[GameC.Upgrade.CASTLE_HEALTH]["lvl_data"]
	max_health = t_health_data[GameState.castle_health_lvl]["value"]
	current_health = max_health
	health_bar.max_value = max_health
	health_bar.value = max_health

func _process(_delta: float) -> void:
	if current_health == max_health:
		health_bar.visible = false
	else:
		health_bar.visible = true

func take_damage(dmg: int) -> void:
	current_health -= dmg
	health_bar.value = current_health
	if current_health <= 0:
		level_over()
		queue_free()

func level_over() -> void:
	Engine.time_scale = 1
	LevelState.level_lost = true
	var enemies: Array[Node] = get_tree().get_nodes_in_group("slime")
	for i in range(enemies.size()):
		enemies[i].get_parent().queue_free()
	GameState.rp += LevelState.earned_rp
	GameState.save_game()
