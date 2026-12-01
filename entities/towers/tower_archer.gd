class_name ArcherTower
extends Tower
## Shoots arrows at its target. Volley fires a fan of `arrows`. Sniper (`aimed_shot`) fires fast
## arrows that steer onto its target and pass through other slimes, so nothing can block them and
## they can't miss, with a crisp pixel trail; its every `crit_every`-th shot is a power shot dealing
## `crit_mult` times damage (gold, bigger, with a gold trail).

const SPREAD: float = deg_to_rad(12) # Angle between neighboring arrows in a volley
const POWER_SHOT_COLOR: Color = Color(1.8, 1.4, 0.5)
const POWER_SHOT_SCALE: float = 1.4
const TRAIL_COLOR: Color = Color(1.0, 0.95, 0.8)
const POWER_TRAIL_COLOR: Color = Color(1.0, 0.8, 0.3)

var shots_fired: int = 0

func _init() -> void:
	tower_type = GameC.TowerType.ARCHER

func try_attack() -> bool:
	var target: SlimeBase = get_target()
	if target == null:
		return false

	shots_fired += 1
	var damage: int = stat("damage")
	var crit_every: int = stat("crit_every", 0)
	var power_shot: bool = crit_every > 0 and shots_fired % crit_every == 0
	if power_shot:
		damage *= stat("crit_mult", 1)

	if stat("aimed_shot", 0):
		var shot: Arrow = Arrow.create_aimed(target, angle_to(target), damage, stat("armor_pierce", 0))
		var trail: ArrowTrail = ArrowTrail.new()
		trail.color = POWER_TRAIL_COLOR if power_shot else TRAIL_COLOR
		trail.arrow_speed = Arrow.AIMED_SPEED
		shot.trail = trail
		if power_shot:
			shot.modulate = POWER_SHOT_COLOR
			shot.scale = Vector2.ONE * POWER_SHOT_SCALE
		targeter.add_child(trail)
		targeter.add_child(shot)
		return true

	var arrows: int = stat("arrows", 1)
	var aim: float = angle_to(target)
	for i in arrows:
		var angle: float = aim + (i - (arrows - 1) / 2.0) * SPREAD
		var arrow: Arrow = Arrow.create(angle, damage, stat("pierce", 1), tower_range, stat("armor_pierce", 0))
		if power_shot:
			arrow.modulate = POWER_SHOT_COLOR
		targeter.add_child(arrow)
	return true

