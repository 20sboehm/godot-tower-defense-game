class_name Zap
extends Sprite2D
## A lightning bolt stretched between two points. Damages and stuns its target on creation;
## Overcharge zaps also weaken it (more damage from every tower while stunned).

const BOLT_TIME: float = 0.5 # How long the bolt stays on screen
const SPRITE_WIDTH: float = 16 # Width of the zap texture in pixels.

var target: SlimeBase
var damage: int
var stun_time: float
var weaken: float
var weaken_time: float

@onready var lifetime_timer: Timer = $LifetimeTimer

static func create(_target: SlimeBase, _damage: int, _stun_time: float, _weaken: float, _weaken_time: float,
		length: float, angle: float) -> Zap:
	var zap: Zap = load("res://entities/projectiles/scenes/zap.tscn").instantiate()
	zap.target = _target
	zap.damage = _damage
	zap.stun_time = _stun_time
	zap.weaken = _weaken
	zap.weaken_time = _weaken_time
	zap.scale.x = length / SPRITE_WIDTH
	zap.rotation = angle
	zap.material.set_shader_parameter("sprite_width", length)
	return zap

func _ready() -> void:
	lifetime_timer.timeout.connect(queue_free)
	lifetime_timer.start(BOLT_TIME)
	target.take_damage(damage)
	target.apply_effect(SlimeBase.Effect.STUN, stun_time)
	if weaken > 0:
		target.apply_effect(SlimeBase.Effect.WEAKENED, weaken_time, weaken)
