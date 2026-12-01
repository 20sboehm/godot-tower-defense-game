class_name ArrowTrail
extends Node2D
## A crisp pixel trail for fast arrows: single-pixel dots dropped along the arrow's path, snapped
## to the map's pixel grid, each fading out quickly. Outlives its arrow until the dots are gone.
##
## The trail's length is set in pixels, so it looks the same whatever the arrow's speed: each dot
## lives as long as the arrow takes to fly LENGTH pixels.

const SPACING: float = 2.0 # Pixels between dots along the path
const LENGTH: float = 60.0 # Pixels of trail behind the arrow
const START_ALPHA: float = 1.0

var color: Color = Color(1.0, 0.95, 0.8)
var arrow_speed: float = 576 ## Set by whoever fires the arrow; sets how long dots last.
var dots: Array[Dictionary] = [] # {"pos": global position, "age": seconds}
var last_pos: Vector2
var started: bool = false
var finished: bool = false

func _ready() -> void:
	z_index = 3 # Just under arrows (4)

## Called by the arrow with its position each frame; fills the gap since last time with dots.
func follow(pos: Vector2) -> void:
	if not started:
		started = true
		last_pos = pos
		return
	var travelled: Vector2 = pos - last_pos
	var length: float = travelled.length()
	if length < SPACING:
		return
	var side: Vector2 = travelled.orthogonal() / length
	var steps: int = floori(length / SPACING)
	for i in range(1, steps + 1):
		# A pixel of sideways jitter now and then makes it read as sparks, not a line.
		var jitter: float = [-1.0, 0.0, 0.0, 1.0].pick_random()
		dots.append({"pos": last_pos + travelled * (i * SPACING / length) + side * jitter, "age": 0.0})
	last_pos += travelled * (steps * SPACING / length)

## The arrow is gone: let the remaining dots fade, then free the trail.
func finish() -> void:
	finished = true

func _process(delta: float) -> void:
	for dot in dots:
		dot["age"] += delta
	var lifetime: float = dot_lifetime()
	dots.assign(dots.filter(func(dot: Dictionary) -> bool: return dot["age"] < lifetime))
	if finished and dots.is_empty():
		queue_free()
	queue_redraw()

func dot_lifetime() -> float:
	return LENGTH / arrow_speed

func _draw() -> void:
	var lifetime: float = dot_lifetime()
	for dot in dots:
		# Stays bright for most of its life, then drops off, so the trail reads clearly.
		var t: float = dot["age"] / lifetime
		var alpha: float = START_ALPHA * (1.0 - t * t)
		var pixel: Vector2 = to_local(dot["pos"]).floor() # Whole map pixels keep it crisp
		draw_rect(Rect2(pixel, Vector2.ONE), Color(color, alpha))
