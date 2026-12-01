class_name FireballTower
extends Tower

@onready var glow: PointLight2D = $Glow

func _init() -> void:
	tower_type = GameC.TowerType.FIREBALL

func try_attack() -> bool:
	var target: SlimeBase = get_target()
	if target == null:
		return false
	var fireball: Fireball = Fireball.create(angle_to(target), tower_range, stat("damage"))
	fireball.blast_radius = stat("blast_radius")
	fireball.burn_dps = stat("burn_dps", 0)
	fireball.fire_patch_time = stat("fire_patch_time", 0)
	fireball.knockback = stat("knockback", 0)
	targeter.add_child(fireball)
	return true

func set_tower_level(new_lvl: int, new_path: int = path) -> void:
	super(new_lvl, new_path)
	glow.energy = glow_energy()
