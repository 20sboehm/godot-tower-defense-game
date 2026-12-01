class_name WaveDef
extends Resource
## One wave of a level: spawn phases that run one after another.
##
## Each spawn waits its own phase's wait_time before the next spawn, so a new phase starts one
## wait of the previous phase after its last spawn.
##
## Healers never come in groups: space them so none is in another's heal range (they move
## 35 px/s and heal within 90 px, so keep them 3s+ apart).

@export var phases: Array[SpawnPhase] = []
