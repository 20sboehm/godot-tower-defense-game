class_name TowerDef
extends Resource
## One tower type: its cost, look, and stats per level. Saved as data/towers/<name>.tres.
##
## To add a tower: add a GameC.TowerType, a .tres in data/towers/ with that type, and the
## tower's scene. The HUD and the unlock menu pick it up.

@export var type: GameC.TowerType
@export var label: String
@export_multiline var description: String
@export var scene: PackedScene
## Sprite sheet with one square frame per level.
@export var sprite: Texture2D
@export var hotkey: Key
@export var cost: int
## RP to unlock in the tower unlock menu. 0 means it's available from the start.
@export var unlock_rp_cost: int
## Level 1 first. Each level lists the tower's full stats at that level.
@export var levels: Array[TowerLevel] = []

func max_level() -> int:
	return levels.size()

## Stats at a level (1-based), e.g. stats(2)["damage"].
func stats(lvl: int) -> Dictionary:
	return levels[lvl - 1].stats

## Gold to go from lvl - 1 to lvl.
func upgrade_cost(lvl: int) -> int:
	return levels[lvl - 1].upgrade_cost

## Total gold spent on a tower at this level (build cost plus upgrades).
func total_cost(lvl: int) -> int:
	var total: int = cost
	for upgrade_lvl in range(2, lvl + 1):
		total += upgrade_cost(upgrade_lvl)
	return total
