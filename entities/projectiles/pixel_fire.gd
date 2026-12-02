class_name PixelFire
extends Node2D
## Crisp pixel flames: single pixels that rise, flicker from white-hot to red, and fade, drawn on
## whole map pixels so they stay sharp at the game's zoom. Used for fire patches (flames across a
## circle on the ground) and burning slimes (a few flames over the slime's body).

const COLORS: Array[Color] = [Color("#fffbe0"), Color("#fde27a"), Color("#f8a23a"), Color("#e8622a"), Color("#b8361a")]

var emitting: bool = true
var rate: float = 20 ## Flames per second
var lifetime: float = 0.5 ## Seconds a flame lives (each one varies a little)
var rise_speed: float = 14 ## Pixels per second upward
var radius: float = 0 ## Above 0: flames start inside this ground circle (squashed for the top-down view)
var box: Rect2 = Rect2() ## Otherwise flames start inside this box (local coordinates)
var opacity: float = 1.0

var flames: Array[Dictionary] = [] # {"pos", "age", "life", "drift"}
var spawn_progress: float = 0

func _process(delta: float) -> void:
	if emitting:
		spawn_progress += rate * delta
		while spawn_progress >= 1.0:
			spawn_progress -= 1.0
			_spawn()
	for flame in flames:
		flame["age"] += delta
		flame["pos"] += Vector2(flame["drift"], -rise_speed) * delta
	flames.assign(flames.filter(func(f: Dictionary) -> bool: return f["age"] < f["life"]))
	queue_redraw()

func is_idle() -> bool:
	return not emitting and flames.is_empty()

func _spawn() -> void:
	var start: Vector2
	if radius > 0:
		var angle: float = randf() * TAU
		var dist: float = sqrt(randf()) * radius
		start = Vector2(cos(angle), sin(angle) * 0.75) * dist
	else:
		start = Vector2(randf_range(box.position.x, box.end.x), randf_range(box.position.y, box.end.y))
	flames.append({"pos": start, "age": 0.0, "life": lifetime * randf_range(0.6, 1.0), "drift": randf_range(-3.0, 3.0)})

func _draw() -> void:
	for flame in flames:
		var t: float = flame["age"] / flame["life"]
		var color: Color = COLORS[mini(int(t * COLORS.size()), COLORS.size() - 1)]
		color.a = opacity * (1.0 if t < 0.7 else (1.0 - t) / 0.3)
		draw_rect(Rect2(flame["pos"].floor(), Vector2.ONE), color)
