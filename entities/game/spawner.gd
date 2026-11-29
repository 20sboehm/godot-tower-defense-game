extends Node2D
## Spawns each wave's enemies along the enemy path, phase by phase.

var phase: int = 0
var remaining_enemies: int = 0
var enemy_type: GameC.EnemyType
var last_offset: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var spawn_timer: Timer = $SpawnTimer
@onready var enemy_path: Path2D = %EnemyPath

func _ready() -> void:
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)

func start_wave() -> void:
	phase = 0
	remaining_enemies = 0
	spawn_timer.start()

func _on_spawn_timer_timeout() -> void:
	if LevelState.is_level_over():
		spawn_timer.stop()
		return

	var wave_data: Array = GameC.level_wave_data[LevelState.level][LevelState.wave]
	var phase_data: Dictionary = wave_data[phase]

	if remaining_enemies == 0: # Starting a new phase
		remaining_enemies = phase_data["count"]
		enemy_type = phase_data["enemy_type"]
		spawn_timer.start(phase_data["wait_time"])

	spawn_enemy(enemy_type)

	remaining_enemies -= 1
	if remaining_enemies > 0:
		return
	if phase + 1 < wave_data.size():
		phase += 1
	else:
		phase = 0
		spawn_timer.stop()
		SignalBus.done_spawning.emit()

func spawn_enemy(e_type: GameC.EnemyType) -> void:
	var scene_path: String = GameC.e_data[e_type]["scene"]
	if scene_path == "":
		push_error("Can't spawn %s: it has no scene" % GameC.EnemyType.find_key(e_type))
		return
	var slime: SlimeBase = load(scene_path).instantiate()

	# Spread slimes slightly so groups don't stack on one line.
	var offset: int = generate_offset()
	slime.h_offset = offset
	slime.v_offset = -offset
	enemy_path.add_child(slime)

func generate_offset() -> int:
	var offset: int = rng.randi_range(-2, 2)
	while offset == last_offset: # Don't repeat offsets
		offset = rng.randi_range(-2, 2)
	last_offset = offset
	return offset
