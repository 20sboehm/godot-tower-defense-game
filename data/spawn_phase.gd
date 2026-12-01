class_name SpawnPhase
extends Resource
## Spawns `count` enemies of one type, `wait_time` seconds apart (see WaveDef).

@export var enemy_type: GameC.EnemyType
@export var count: int = 1
@export var wait_time: float = 1.0
