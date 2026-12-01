class_name ZapTower
extends Tower
## Zaps its target (by target mode), then chains to the closest slimes one after another.

const CHAIN_RANGE: float = 120

@onready var chain_timer: Timer = $Targeter/ChainTimer
@onready var glow: PointLight2D = $Glow

func _init() -> void:
	tower_type = GameC.TowerType.ZAP

func try_attack() -> bool:
	var target: SlimeBase = get_target()
	if target == null:
		return false
	_zap_chain(target)
	return true

func set_tower_level(new_lvl: int) -> void:
	super(new_lvl)
	glow.energy = glow_energy()

func get_enemies_in_range() -> Array[SlimeBase]:
	var unzapped: Array[SlimeBase] = []
	for slime in super():
		if not slime.is_stunned():
			unzapped.append(slime)
	return unzapped

## Zaps `first`, then keeps jumping to the closest unzapped slime near the last one hit.
## Only positions are carried between jumps, so slimes dying mid-chain are safe.
func _zap_chain(first: SlimeBase) -> void:
	var from: Vector2 = targeter.global_position
	var target: SlimeBase = first
	var zaps_left: int = stat("zap_count")
	var damage: int = stat("damage")
	
	while true:
		var to: Vector2 = target.get_hit_position()
		var zap: Zap = Zap.create(target, damage, from.distance_to(to), from.angle_to_point(to))
		targeter.add_child(zap)
		zap.global_position = (from + to) / 2
		
		zaps_left -= 1
		if zaps_left <= 0:
			return
		
		from = to
		chain_timer.start()
		await chain_timer.timeout # If the tower is sold, the timer is freed and the chain just stops.
		
		target = get_closest_enemy(from, _unzapped_slimes_near(from))
		if target == null:
			return

func _unzapped_slimes_near(pos: Vector2) -> Array[SlimeBase]:
	var slimes: Array[SlimeBase] = []
	for node in get_tree().get_nodes_in_group("slime"):
		var slime: SlimeBase = node.get_parent()
		if slime.is_targetable() and not slime.is_stunned() \
				and pos.distance_to(slime.get_hit_position()) < CHAIN_RANGE:
			slimes.append(slime)
	return slimes
