class_name Fireball
extends Area2D

const SPEED: float = 150
const EXPLOSION_SCENE: PackedScene = preload("res://entities/projectiles/scenes/fireball_explosion.tscn")

var velocity: Vector2
var proj_range: float
var damage: int
# Passed on to the explosion (see FireballExplosion).
var blast_radius: float = FireballExplosion.BASE_RADIUS
var burn_dps: float = 0
var fire_patch_time: float = 0
var slow_time: float = 0
var aftershock: bool = false
var exploded: bool = false # Only ever spawn one explosion.

@onready var lifetime_timer: Timer = $LifetimeTimer

static func create(angle: float, _range: float, _damage: int) -> Fireball:
	var fireball: Fireball = load("res://entities/projectiles/scenes/fireball.tscn").instantiate()
	fireball.velocity = Vector2.RIGHT.rotated(angle) * SPEED
	fireball.rotation = angle + PI * 0.5
	fireball.proj_range = _range
	fireball.damage = _damage
	return fireball

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	lifetime_timer.timeout.connect(explode)
	var lifetime: float = proj_range / SPEED
	lifetime_timer.start(lifetime * 1.2)

## On physics ticks, so the collision check sees every step of the flight.
func _physics_process(delta: float) -> void:
	position += velocity * delta

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("slime") and area.get_parent().is_targetable():
		# Physics callbacks can't add Area2Ds directly, so defer the explosion.
		explode.call_deferred()

func explode() -> void:
	if exploded:
		return
	exploded = true
	var explosion: FireballExplosion = EXPLOSION_SCENE.instantiate()
	explosion.position = position
	explosion.damage = damage
	explosion.blast_radius = blast_radius
	explosion.burn_dps = burn_dps
	explosion.fire_patch_time = fire_patch_time
	explosion.slow_time = slow_time
	explosion.aftershock = aftershock
	get_parent().add_child(explosion)
	queue_free()
