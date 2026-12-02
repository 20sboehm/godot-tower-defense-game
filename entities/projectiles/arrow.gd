class_name Arrow
extends Area2D
## An arrow. Normal arrows fly straight and hit the first slimes they touch (up to `pierce`).
## Sniper arrows (create_aimed) fly fast, steer onto one target, and pass through every other
## slime, so nothing can block them and they can't miss. They leave an ArrowTrail.

const SPEED: float = 400
const AIMED_SPEED: float = 576
const AIMED_LIFETIME: float = 1.0 # Gives up if it hasn't landed by then

var velocity: Vector2
var damage: int
var pierce: int
var armor_pierce: int
var proj_range: float
var aimed: bool = false
var target: SlimeBase = null ## Aimed arrows: the only slime they can hit.
var trail: ArrowTrail = null ## Aimed arrows only; set by whoever fires it.
var burn_dps: float = 0 ## Above 0, hits also set the slime on fire (castle Burning arrows)
var burn_time: float = 0

@onready var lifetime_timer: Timer = $LifetimeTimer

static func create(angle: float, _damage: int, _pierce: int, _range: float, _armor_pierce: int = 0) -> Arrow:
	var arrow: Arrow = load("res://entities/projectiles/scenes/arrow.tscn").instantiate()
	arrow.velocity = Vector2.RIGHT.rotated(angle) * SPEED
	arrow.rotation = angle + PI * 0.5
	arrow.damage = _damage
	arrow.pierce = _pierce
	arrow.armor_pierce = _armor_pierce
	arrow.proj_range = _range
	return arrow

## A fast arrow that steers onto `_target` and ignores every other slime.
static func create_aimed(_target: SlimeBase, angle: float, _damage: int, _armor_pierce: int) -> Arrow:
	var arrow: Arrow = create(angle, _damage, 1, 0, _armor_pierce)
	arrow.aimed = true
	arrow.target = _target
	arrow.velocity = Vector2.RIGHT.rotated(angle) * AIMED_SPEED
	return arrow

func _ready() -> void:
	lifetime_timer.timeout.connect(queue_free)
	if aimed:
		lifetime_timer.start(AIMED_LIFETIME)
		if trail:
			trail.follow(global_position)
		return
	area_entered.connect(_on_area_entered)
	var lifetime: float = proj_range / SPEED
	lifetime_timer.start(lifetime * 1.2) # A little extra range for pierce

## Aimed arrows steer every frame (smooth, and they can't miss anyway). Normal arrows move on
## physics ticks so every collision check sees them, at any game speed (see set_time_scale).
func _process(delta: float) -> void:
	if aimed:
		_steer(delta)

func _physics_process(delta: float) -> void:
	if not aimed:
		position += velocity * delta

## Aimed arrows: head straight for the target each frame and land when they reach it.
func _steer(delta: float) -> void:
	if not is_instance_valid(target) or not target.is_targetable():
		queue_free() # Something else killed it first.
		return
	var to_target: Vector2 = target.get_hit_position() - global_position
	var step: float = AIMED_SPEED * delta
	if to_target.length() <= step:
		_hit(target)
		queue_free()
		return
	global_position += to_target.normalized() * step
	global_rotation = to_target.angle() + PI * 0.5
	if trail:
		trail.follow(global_position)

func _exit_tree() -> void:
	if is_instance_valid(trail):
		trail.finish()

func _on_area_entered(area: Area2D) -> void:
	if pierce <= 0 or not area.is_in_group("slime"):
		return
	var slime: SlimeBase = area.get_parent()
	if not slime.is_targetable():
		return
	_hit(slime)
	pierce -= 1
	if pierce == 0:
		queue_free()

func _hit(slime: SlimeBase) -> void:
	slime.take_damage(damage, armor_pierce)
	if burn_dps > 0:
		slime.apply_effect(SlimeBase.Effect.BURN, burn_time, burn_dps)
