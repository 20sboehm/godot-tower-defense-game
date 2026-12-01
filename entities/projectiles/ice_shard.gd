class_name IceShard
extends Area2D
## Fired by ice slimes. Freezes the first tower it hits.

const SPEED: float = 200

var velocity: Vector2
var exploded: bool = false

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var lifetime_timer: Timer = $LifetimeTimer

static func create(angle: float) -> IceShard:
	var ice_shard: IceShard = load("res://entities/projectiles/scenes/ice_shard.tscn").instantiate()
	ice_shard.velocity = Vector2.RIGHT.rotated(angle) * SPEED
	ice_shard.rotation = angle + PI * 0.5
	return ice_shard

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	lifetime_timer.timeout.connect(die)

## On physics ticks, so the collision check sees every step of the flight.
func _physics_process(delta: float) -> void:
	if not exploded:
		position += velocity * delta

func _on_body_entered(body: Node2D) -> void:
	if exploded or not body is Tower or not body.can_be_iced():
		return
	body.set_iced()
	exploded = true
	anim.play("die")

func die() -> void:
	queue_free()
