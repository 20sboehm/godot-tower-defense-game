class_name FireballTower
extends Tower

@onready var glow: PointLight2D = $Glow

func _init() -> void:
	tower_type = GameC.TowerType.FIREBALL

func try_attack() -> bool:
	var target: SlimeBase = get_target()
	if target == null:
		return false
	targeter.add_child(Fireball.create(angle_to(target), tower_range, stat("damage")))
	return true

func set_tower_level(new_lvl: int) -> void:
	super(new_lvl)
	glow.energy = glow_energy()
