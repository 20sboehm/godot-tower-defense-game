class_name LevelDef
extends Resource
## One level: its map, menu icon and waves. Saved as data/levels/level_<number>.tres.
##
## To add a level: make its scene and a .tres in data/levels/ with the next `number`.
## Clearing level N unlocks level N + 1.

## Levels are numbered 1, 2, 3... with no gaps.
@export var number: int
@export var label: String
@export_file("*.tscn") var scene: String
@export var icon: Texture2D
## Brightness of every glow (towers, fire, heals) on this map. Bright maps like snow need less,
## or additive light washes them out.
@export var light_scale: float = 1.0
## Research points for winning this level the first time (on top of 1 RP per new wave cleared).
@export var win_rp: int = 10
## Wave 1 first.
@export var waves: Array[WaveDef] = []

func wave_count() -> int:
	return waves.size()

## Phases of a wave (1-based).
func wave_phases(wave: int) -> Array[SpawnPhase]:
	return waves[wave - 1].phases
