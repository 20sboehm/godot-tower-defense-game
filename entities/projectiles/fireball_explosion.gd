class_name FireballExplosion
extends Area2D
## Damages every slime it touches. Freed by its animation. Inferno explosions also set slimes on
## fire and leave a FirePatch; Meteor explosions knock slimes back.

const FLASH_TIME: float = 0.1
const BASE_RADIUS: float = 35 # Radius of the collision shape and sprite at scale 1
const BURN_TIME: float = 2.0

var damage: int
var blast_radius: float = BASE_RADIUS
var burn_dps: float = 0
var fire_patch_time: float = 0
var knockback: float = 0
var hit: Dictionary = {} # Slimes already hit, so knocked-back ones can't be hit twice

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
	if knockback > 0:
		slime.knock_back(knockback)

## The patch goes first under the enemy path, so slimes walk over it rather than under it.
func _leave_fire_patch() -> void:
	var patch: FirePatch = FirePatch.create(blast_radius, burn_dps, fire_patch_time)
	var enemy_path: Node = get_tree().current_scene.get_node_or_null("%EnemyPath")
	var parent: Node = enemy_path if enemy_path else get_parent()
	parent.add_child(patch)
	parent.move_child(patch, 0)
	patch.global_position = global_position

func destroy_self() -> void:
	queue_free()
