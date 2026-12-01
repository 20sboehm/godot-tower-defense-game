extends SlimeBase
## Periodically heals nearby slimes.

const HEAL_AMOUNT: int = 10
const HEAL_COOLDOWN: float = 1.5
const GLOW_COLOR: Color = Color(0.73, 1, 0.7)
const GLOW_OFF: Color = Color(0.73, 1, 0.7, 0.0)

var heal_cooldown_progress: float = 0

@onready var heal_targeter: Area2D = $HealTargeter
@onready var heal_delay: Timer = $HealTargeter/HealDelay
@onready var glow: PointLight2D = $Glow

func _ready() -> void:
	super()
	heal_delay.timeout.connect(_heal_nearby)
	glow.color = GLOW_OFF

func _process(delta: float) -> void:
	super(delta)
	if is_dead or is_stunned():
		return

	heal_cooldown_progress += delta
	if heal_cooldown_progress < HEAL_COOLDOWN:
		return
	heal_cooldown_progress = 0

	var tween: Tween = create_tween()
	tween.tween_property(glow, "color", GLOW_COLOR, 0.5)
	tween.tween_property(glow, "color", GLOW_OFF, 0.5)
	heal_delay.start()

func _heal_nearby() -> void:
	if is_dead:
		return
	for area in heal_targeter.get_overlapping_areas():
		if area.is_in_group("slime") and area.get_parent() != self:
			area.get_parent().heal(HEAL_AMOUNT)
