class_name Arrow
extends Area2D

const SPEED: float = 400

var velocity: Vector2
var damage: int
var pierce: int
var proj_range: float

@onready var lifetime_timer: Timer = $LifetimeTimer

static func create(angle: float, _damage: int, _pierce: int, _range: float) -> Arrow:
	var arrow: Arrow = load("res://entities/projectiles/scenes/arrow.tscn").instantiate()
	arrow.velocity = Vector2.RIGHT.rotated(angle) * SPEED
	arrow.rotation = angle + PI * 0.5
	arrow.damage = _damage
	arrow.pierce = _pierce
	arrow.proj_range = _range
	return arrow

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	lifetime_timer.timeout.connect(queue_free)
	var lifetime: float = proj_range / SPEED
	lifetime_timer.start(lifetime * 1.2) # A little extra range for pierce

func _process(delta: float) -> void:
	position += velocity * delta

func _on_area_entered(area: Area2D) -> void:
	if pierce <= 0 or not area.is_in_group("slime"):
		return
	var slime: SlimeBase = area.get_parent()
	if not slime.is_targetable():
		return
	slime.take_damage(damage)
	pierce -= 1
	if pierce == 0:
		queue_free()
