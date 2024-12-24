extends Control

@onready var research_points: Label = %ResearchPointsLabel
@onready var fireball_tower_upgrade: Button = %FireballTowerUpgrade
@onready var zap_tower_upgrade: Button = %ZapTowerUpgrade
@onready var beam_tower_upgrade: Button = %BeamTowerUpgrade
@onready var oven_tower_upgrade: Button = %OvenTowerUpgrade
@onready var back_button: Button = $BackButton

func _ready() -> void:
	back_button.button_down.connect(_on_back_button_down)
	fireball_tower_upgrade.button_down.connect(_on_fireball_button_down)
	zap_tower_upgrade.button_down.connect(_on_zap_button_down)
	beam_tower_upgrade.button_down.connect(_on_beam_button_down)
	oven_tower_upgrade.button_down.connect(_on_oven_button_down)

func _process(_delta: float) -> void:
	research_points.text = "RP: " + str(GameState.rp)
	set_button_state(fireball_tower_upgrade, GameC.TowerType.FIREBALL, GameState.fireball_tower_unlocked)
	set_button_state(zap_tower_upgrade, GameC.TowerType.ZAP, GameState.zap_tower_unlocked)
	set_button_state(beam_tower_upgrade, GameC.TowerType.BEAM, GameState.beam_tower_unlocked)
	set_button_state(oven_tower_upgrade, GameC.TowerType.OVEN, GameState.oven_tower_unlocked)

func set_button_state(button: Button, t_type: GameC.TowerType, unlocked_condition: bool) -> void:
	if unlocked_condition:
		button.text = "UNLOCKED"
		button.disabled = true
	else:
		button.text = "Unlock\n" + str(GameC.t_data[t_type]["unlock_rp_cost"])
		button.disabled = GameState.rp < GameC.t_data[t_type]["unlock_rp_cost"]

func _on_back_button_down() -> void:
	get_tree().change_scene_to_file("res://ui/scenes/menu_command_center.tscn")

func _on_fireball_button_down() -> void:
	GameState.rp -= GameC.t_data[GameC.TowerType.FIREBALL]["unlock_rp_cost"]
	GameState.fireball_tower_unlocked = true

func _on_zap_button_down() -> void:
	GameState.rp -= GameC.t_data[GameC.TowerType.ZAP]["unlock_rp_cost"]
	GameState.zap_tower_unlocked = true

func _on_beam_button_down() -> void:
	GameState.rp -= GameC.t_data[GameC.TowerType.BEAM]["unlock_rp_cost"]
	GameState.beam_tower_unlocked = true

func _on_oven_button_down() -> void:
	GameState.rp -= GameC.t_data[GameC.TowerType.OVEN]["unlock_rp_cost"]
	GameState.oven_tower_unlocked = true
