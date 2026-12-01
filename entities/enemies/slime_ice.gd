extends SlimeBase
## Shoots ice shards that slow nearby towers.

const ATTACK_COOLDOWN: float = 5.0

var atk_cooldown_progress: float = ATTACK_COOLDOWN # Ready to fire on spawn.

@onready var tower_targeter: Area2D = %TowerTargeter

func _process(delta: float) -> void:
	super(delta)
	if is_dead or is_stunned():
		return

	atk_cooldown_progress += delta
	if atk_cooldown_progress < ATTACK_COOLDOWN:
		return

	var targets: Array[Node2D] = []
	for body in tower_targeter.get_overlapping_bodies():
		if body is Tower and body.can_be_iced():
			targets.append(body)
	var target: Node2D = get_closest(global_position, targets)
	if target == null:
		return

	var ice_shard: IceShard = IceShard.create(global_position.angle_to_point(target.global_position))
	ice_shard.position = position - get_parent().global_position
	get_parent().add_child(ice_shard)
	atk_cooldown_progress = 0
