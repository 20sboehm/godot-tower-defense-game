class_name ArcherTower
extends Tower

func _init() -> void:
	tower_type = GameC.TowerType.ARCHER

func try_attack() -> bool:
	var target: SlimeBase = get_target()
	if target == null:
		return false
	targeter.add_child(Arrow.create(angle_to(target), stat("damage"), stat("pierce"), tower_range))
	return true
