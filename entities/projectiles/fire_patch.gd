class_name FirePatch
extends Area2D
## Burning ground left by Inferno fireballs. Sets every slime standing in it on fire, so they
## keep burning (and can't be healed) while they walk through.

const TICK: float = 0.25
const TICK_BURN_TIME: float = 0.6 # Each tick's burn outlasts the next tick, so it never gaps.
const FADE_TIME: float = 0.6
const GROUND_COLOR: Color = Color(1.0, 0.45, 0.1, 0.16)
const FLAME: Texture2D = preload("res://entities/projectiles/dot.png")

var radius: float
var burn_dps: float
var lifetime: float
var age: float = 0
var tick_progress: float = 0
var flames: CPUParticles2D

static func create(_radius: float, _burn_dps: float, _lifetime: float) -> FirePatch:
	var patch: FirePatch = FirePatch.new()
	patch.radius = _radius
	patch.burn_dps = _burn_dps
	patch.lifetime = _lifetime
	return patch

func _ready() -> void:
	monitorable = false
	var shape: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)

	flames = CPUParticles2D.new()
	flames.texture = FLAME
	flames.amount = maxi(int(radius * 0.6), 8)
	flames.lifetime = 0.7
	flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = radius * 0.85
	flames.direction = Vector2.UP
	flames.spread = 15
	flames.gravity = Vector2(0, -12)
	flames.initial_velocity_min = 4
	flames.initial_velocity_max = 12
	flames.scale_amount_min = 1.0
	flames.scale_amount_max = 2.0
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(1.0, 0.9, 0.45, 1))
	ramp.set_color(1, Color(0.6, 0.1, 0.05, 0))
	ramp.add_point(0.4, Color(1.0, 0.45, 0.1, 0.9))
	flames.color_ramp = ramp
	add_child(flames)

func _draw() -> void:
	var fade: float = clampf((lifetime + FADE_TIME - age) / FADE_TIME, 0, 1)
	draw_circle(Vector2.ZERO, radius, Color(GROUND_COLOR, GROUND_COLOR.a * fade))

func _process(delta: float) -> void:
	age += delta
	queue_redraw()
	if age >= lifetime:
		flames.emitting = false
		if age >= lifetime + FADE_TIME:
			queue_free()
		return

	tick_progress += delta
	if tick_progress < TICK:
		return
	tick_progress -= TICK
	for area in get_overlapping_areas():
		if area.is_in_group("slime") and area.get_parent().is_targetable():
			area.get_parent().apply_effect(SlimeBase.Effect.BURN, TICK_BURN_TIME, burn_dps)
