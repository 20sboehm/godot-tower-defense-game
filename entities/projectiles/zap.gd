class_name Zap
extends Sprite2D
## A lightning bolt stretched between two points. Stuns and damages its target on creation.

const ZAP_TIME: float = 0.5
const SPRITE_WIDTH: float = 16 # Width of the zap texture in pixels.

var target: SlimeBase
var damage: int

@onready var lifetime_timer: Timer = $LifetimeTimer

static func create(_target: SlimeBase, _damage: int, length: float, angle: float) -> Zap:
	var zap: Zap = load("res://entities/projectiles/scenes/zap.tscn").instantiate()
	zap.target = _target
	zap.damage = _damage
	zap.scale.x = length / SPRITE_WIDTH
	zap.rotation = angle
	zap.material.set_shader_parameter("sprite_width", length)
	return zap

func _ready() -> void:
	lifetime_timer.timeout.connect(queue_free)
	lifetime_timer.start(ZAP_TIME)
	target.take_damage(damage)
	target.apply_effect(SlimeBase.Effect.STUN, ZAP_TIME)
