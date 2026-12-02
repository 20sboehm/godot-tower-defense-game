class_name FirePatch
extends Area2D
## Burning ground left by Inferno fireballs. Sets every slime standing in it on fire, so they
## keep burning (and can't be healed) while they walk through.
##
## Looks: glowing ember pixels scattered over the burning area, with pixel flames rising from it
## (PixelFire). Both stay inside the patch's real radius, so you can see exactly what burns.

const TICK: float = 0.25
const TICK_BURN_TIME: float = 0.6 # Each tick's burn outlasts the next tick, so it never gaps.
const FADE_TIME: float = 0.6
const EMBER_DENSITY: float = 0.035 # Embers per square pixel of ground
const EMBER_COLORS: Array[Color] = [Color("#6a1c0c"), Color("#b8361a"), Color("#e8622a")]

var radius: float
var burn_dps: float
var lifetime: float
var age: float = 0
var tick_progress: float = 0
var flames: PixelFire
var embers: Array[Vector2] = []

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

	var count: int = int(PI * radius * radius * 0.75 * EMBER_DENSITY)
	for i in count:
		var angle: float = randf() * TAU
		var dist: float = sqrt(randf()) * radius * 0.95
		embers.append(Vector2(cos(angle), sin(angle) * 0.75) * dist)

	flames = PixelFire.new()
	flames.radius = radius * 0.85
	flames.rate = radius * 1.6
	flames.lifetime = 0.6
	flames.rise_speed = 10
	add_child(flames)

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

## Embers flicker between dark and bright red, and fade out at the end.
func _draw() -> void:
	var fade: float = clampf((lifetime + FADE_TIME - age) / FADE_TIME, 0, 1)
	var flicker: int = int(age * 8)
	for i in embers.size():
		var color: Color = EMBER_COLORS[(i + flicker * (i % 3 + 1)) % EMBER_COLORS.size()]
		color.a = 0.85 * fade
		draw_rect(Rect2(embers[i].floor(), Vector2.ONE), color)
