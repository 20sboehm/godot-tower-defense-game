class_name FireballExplosion
extends Area2D
## Damages every slime it touches. Freed by its animation. Inferno explosions also set slimes on
## fire and leave a FirePatch; Meteor explosions slow slimes down, and with the Aftershock research
## a half-damage second blast follows.

const FLASH_TIME: float = 0.1
const BASE_RADIUS: float = 35 # Radius of the collision shape and sprite at scale 1
const BURN_TIME: float = 2.0
const METEOR_SLOW: float = 0.5 # Fraction of speed removed
const AFTERSHOCK_DELAY: float = 0.4

var damage: int
var blast_radius: float = BASE_RADIUS
var burn_dps: float = 0
var fire_patch_time: float = 0
var slow_time: float = 0
var aftershock: bool = false
var hit: Dictionary = {} # Slimes already hit, so none is hit twice

@onready var point_light_2d: PointLight2D = $PointLight2D

func _ready() -> void:
	# The animation turns the damage area on for 0.1s. Running it on physics ticks means at
	# least a few collision checks always see it, even at high game speeds.
	$AnimationPlayer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	scale = Vector2.ONE * (blast_radius / BASE_RADIUS)
	area_entered.connect(_on_area_entered)
	get_tree().create_timer(FLASH_TIME, false).timeout.connect(point_light_2d.queue_free)
	if fire_patch_time > 0:
		_leave_fire_patch.call_deferred()
	if aftershock:
		_schedule_aftershock()

func _on_area_entered(area: Area2D) -> void:
	if not area.is_in_group("slime"):
		return
	var slime: SlimeBase = area.get_parent()
	if not slime.is_targetable() or hit.has(slime):
		return
	hit[slime] = true
	slime.take_damage(damage)
	if burn_dps > 0:
		slime.apply_effect(SlimeBase.Effect.BURN, BURN_TIME, burn_dps)
	if slow_time > 0:
		slime.apply_effect(SlimeBase.Effect.SLOW, slow_time, METEOR_SLOW)

## The patch goes first under the enemy path, so slimes walk over it rather than under it.
func _leave_fire_patch() -> void:
	var patch: FirePatch = FirePatch.create(blast_radius, burn_dps, fire_patch_time)
	var enemy_path: Node = get_tree().current_scene.get_node_or_null("%EnemyPath")
	var parent: Node = enemy_path if enemy_path else get_parent()
	parent.add_child(patch)
	parent.move_child(patch, 0)
	patch.global_position = global_position

## The echo is a new explosion (this one frees itself before then), at half damage and without
## its own aftershock.
func _schedule_aftershock() -> void:
	var parent: Node = get_parent()
	var at: Vector2 = global_position
	var echo_damage: int = maxi(damage / 2, 1)
	var radius: float = blast_radius
	var slow: float = slow_time
	get_tree().create_timer(AFTERSHOCK_DELAY, false).timeout.connect(func() -> void:
		if not is_instance_valid(parent):
			return # The tower was sold.
		var echo: FireballExplosion = Fireball.EXPLOSION_SCENE.instantiate()
		echo.damage = echo_damage
		echo.blast_radius = radius
		echo.slow_time = slow
		parent.add_child(echo)
		echo.global_position = at)

func destroy_self() -> void:
	queue_free()
