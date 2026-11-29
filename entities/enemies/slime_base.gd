class_name SlimeBase
extends PathFollow2D
## A slime that walks along the level's path. Basic slimes use this script directly with
## `enemy_type` set in the inspector; slimes with abilities extend it.

const FLASH_COLOR: Color = Color(2, 2, 2)

@export var enemy_type: GameC.EnemyType

var is_dead: bool = false
var is_zapped: bool = false
var max_health: int
var health: int
var speed: float
var tower_damage: int

@onready var hitbox: Area2D = $Hitbox
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var flash_timer: Timer = $FlashTimer
@onready var zap_timer: Timer = $ZapTimer
@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var heal_particles: CPUParticles2D = $HealParticles
@onready var heal_time: Timer = $HealTime
@onready var health_bar: ProgressBar = get_node_or_null("HealthBar")

func _init() -> void:
	# Must be set before the slime enters the tree; PathFollow2D rotates its children to face
	# along the path on entering, and turning `rotates` off later doesn't undo that.
	rotates = false
	loop = false

func _ready() -> void:
	hitbox.add_to_group("slime")

	var data: Dictionary = GameC.e_data[enemy_type]
	max_health = data["hp"]
	health = max_health
	speed = data["speed"]
	tower_damage = data["tower_damage"]

	if health_bar:
		BarStyle.apply_health(health_bar)
		health_bar.max_value = max_health
	update_health_bar()

	hitbox.area_entered.connect(_on_area_entered)
	flash_timer.timeout.connect(_on_flash_timer_timeout)
	zap_timer.timeout.connect(_on_zap_timer_timeout)
	heal_time.timeout.connect(_on_heal_time_timeout)

func _process(delta: float) -> void:
	if is_dead or is_zapped:
		return

	progress += speed * delta
	if progress_ratio >= 1.0:
		queue_free()

## Where towers aim and measure distance to.
func get_hit_position() -> Vector2:
	return hitbox.global_position

func is_targetable() -> bool:
	return not is_dead

func take_damage(damage: int) -> void:
	if is_dead:
		return
	health -= damage
	update_health_bar()
	modulate = FLASH_COLOR
	flash_timer.start()
	if health <= 0:
		start_dying()

## Stops the slime for `time` seconds and deals damage.
func set_zapped(time: float, damage: int) -> void:
	if is_dead:
		return
	flash_timer.stop()
	health -= damage
	update_health_bar()
	modulate = FLASH_COLOR
	is_zapped = true
	zap_timer.start(time)
	if health <= 0:
		start_dying()

func heal(amount: int) -> void:
	if is_dead:
		return
	heal_particles.emitting = true
	heal_time.start()
	health = mini(health + amount, max_health)
	update_health_bar()

func start_dying() -> void:
	is_dead = true
	animation_player.play("die")

## Called by the "die" animation when it finishes.
func die() -> void:
	SignalBus.enemy_killed.emit(enemy_type)
	queue_free()

func update_health_bar() -> void:
	if not health_bar:
		return
	health_bar.value = health
	health_bar.visible = health < max_health

## Shared by abilities that target towers (e.g. the ice slime).
func get_closest(from: Vector2, nodes: Array[Node2D]) -> Node2D:
	var closest: Node2D = null
	var min_distance: float = INF
	for node in nodes:
		var distance: float = from.distance_to(node.global_position)
		if distance < min_distance:
			min_distance = distance
			closest = node
	return closest

func _on_flash_timer_timeout() -> void:
	if not is_zapped:
		modulate = Color.WHITE

func _on_zap_timer_timeout() -> void:
	is_zapped = false
	modulate = Color.WHITE

func _on_area_entered(area: Area2D) -> void:
	if area is Castle and not is_dead:
		area.take_damage(tower_damage)
		queue_free()

func _on_heal_time_timeout() -> void:
	heal_particles.emitting = false
