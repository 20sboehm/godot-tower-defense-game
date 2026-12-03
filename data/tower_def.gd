class_name TowerDef
extends Resource
## One tower type: its cost, look, and stats per level. Saved as data/towers/<name>.tres.
##
## To add a tower: add a GameC.TowerType, a .tres in data/towers/ with that type, and the
## tower's scene. The HUD picks it up; research decides when it's unlocked (see GameC).
##
## Levels: `levels` are shared. A tower with `paths` then continues on one of its two paths,
## chosen when upgrading past the last shared level. Both paths must have the same number of
## levels, and the same cost for their first level (the price shown before a path is picked);
## later levels can cost different amounts. `path` arguments below are the chosen path's index,
## or -1 before one is chosen.

@export var type: GameC.TowerType
@export var label: String
@export_multiline var description: String
@export var scene: PackedScene
## Sprite sheet of square frames; see TowerLevel.sprite_frame.
@export var sprite: Texture2D
@export var hotkey: Key
@export var cost: int
## Shared levels, level 1 first. Each level lists the tower's full stats at that level.
@export var levels: Array[TowerLevel] = []
## Two upgrade paths after the shared levels, or none.
@export var paths: Array[TowerPath] = []

func has_paths() -> bool:
	return not paths.is_empty()

func max_level() -> int:
	return levels.size() + (paths[0].levels.size() if has_paths() else 0)

## True at the last shared level of a tower with paths: the next upgrade picks a path.
func is_branch_point(lvl: int) -> bool:
	return has_paths() and lvl == levels.size()

## Level data at a level (1-based). Levels past the shared ones need a chosen path.
func level_data(lvl: int, path: int) -> TowerLevel:
	if lvl <= levels.size():
		return levels[lvl - 1]
	assert(path >= 0, "Level %d of %s needs a path" % [lvl, label])
	return paths[path].levels[lvl - levels.size() - 1]

## Stats at a level, e.g. stats(2, -1)["damage"].
func stats(lvl: int, path: int) -> Dictionary:
	return level_data(lvl, path).stats

## Gold to go from lvl - 1 to lvl. At the branch point (path -1) both paths cost the same.
func upgrade_cost(lvl: int, path: int) -> int:
	return level_data(lvl, maxi(path, 0) if lvl > levels.size() else path).upgrade_cost

## Total gold spent on a tower at this level (build cost plus upgrades).
func total_cost(lvl: int, path: int) -> int:
	var total: int = cost
	for upgrade_lvl in range(2, lvl + 1):
		total += upgrade_cost(upgrade_lvl, path)
	return total

## Sprite sheet frame for a level.
func sprite_frame(lvl: int, path: int) -> int:
	var frame: int = level_data(lvl, path).sprite_frame
	return frame if frame >= 0 else lvl - 1

## The name a tower goes by: "Sniper Archer" once a path is chosen, else e.g. "Archer Tower".
func display_name(path: int) -> String:
	if path < 0:
		return label
	return "%s %s" % [paths[path].name, label.trim_suffix(" Tower")]
