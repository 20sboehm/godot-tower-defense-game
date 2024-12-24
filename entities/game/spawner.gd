extends Node2D

var last_offset: int = -1

var last_path: int = -1
var phase: int = 0
var remaining_enemies: int = 0
var enemy_type: GameC.EnemyType

@onready var spawn_timer: Timer = $SpawnTimer
@onready var enemy_path: Path2D = %EnemyPath

func _ready() -> void:
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)

func _on_spawn_timer_timeout() -> void:
	if LevelState.level_won or LevelState.level_lost:
		spawn_timer.stop()
		return
	
	var wave_data: Array = GameC.level_wave_data[LevelState.level][LevelState.wave]
	var phase_data: Dictionary = wave_data[phase]
	
	if remaining_enemies == 0:
		remaining_enemies = phase_data["count"]
		enemy_type = phase_data["enemy_type"]
		spawn_timer.stop()
		spawn_timer.wait_time = phase_data["wait_time"]
		spawn_timer.start()
	
	spawn_enemy(enemy_type)
	
	remaining_enemies -= 1
	if remaining_enemies == 0:
		if phase + 1 < wave_data.size():
			phase += 1
		else:
			phase = 0
			spawn_timer.stop()
			SignalBus.done_spawning.emit()

func spawn_enemy(e_type: GameC.EnemyType) -> void:
	var slime: SlimeBase = load(GameC.enemy_scene_dirs[e_type]).instantiate()
	
	var offset: int = generate_offset()
	slime.h_offset = offset
	slime.v_offset = offset * -1
	enemy_path.add_child(slime)

func generate_offset() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	
	var offset: int = rng.randi_range(-2, 2)
	while offset == last_offset: # Don't repeat offsets
		offset = rng.randi_range(-2, 2)
	
	last_offset = offset
	return offset

func start_wave() -> void:
	spawn_timer.start()
