extends SlimeBase

var heal_ready: bool = false
var glow_color: Color = Color(0.73, 1 , 0.7)
var transparent: Color = Color(0.73, 1 , 0.7, 0.0)

@onready var health_bar: ProgressBar = $HealthBar
@onready var heal_targeter: Area2D = $HealTargeter
@onready var heal_timer: Timer = $HealTargeter/HealTimer
@onready var heal_delay: Timer = $HealTargeter/HealDelay
@onready var sprite: Sprite2D = $Sprite2D
@onready var glow: PointLight2D = $Glow

func _init() -> void:
	set_inspector_properties()

func _ready() -> void:
	enemy_type = GameC.EnemyType.ICE_SLIME
	initialize_enemy()
	health_bar.max_value = max_health
	health_bar.value = health
	
	heal_timer.timeout.connect(_on_heal_timer_timeout)
	heal_delay.timeout.connect(_heal_target)
	
	glow.color = transparent

func _process(delta: float) -> void:
	health_bar.value = health
	if health == max_health:
		health_bar.visible = false
	else:
		health_bar.visible = true
	
	if is_dead or is_zapped:
		return
	
	progress_ratio += speed * delta / get_parent().curve.get_baked_length()
	if progress_ratio == 1.0:
		queue_free()
	
	# --------------------------------
	# ---------- SLIME HEAL ----------
	# --------------------------------
	
	if not heal_ready:
		return
	
	var tween: Tween = get_tree().create_tween()
	tween.tween_property(glow, "color", glow_color, 0.5)
	tween.tween_property(glow, "color", transparent, 0.5)
	
	heal_delay.start()
	heal_timer.start()
	
	heal_ready = false

func _on_heal_timer_timeout() -> void:
	heal_ready = true

func _heal_target() -> void:
	var heal_targets: Array[Area2D] = heal_targeter.get_overlapping_areas()
	heal_targets = heal_targets.filter(
		func(target: Node2D) -> bool: return target.is_in_group("slime") and target.get_parent() != self
	)
	
	for target in heal_targets:
		target.get_parent().heal(3)
