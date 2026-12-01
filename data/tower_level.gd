class_name TowerLevel
extends Resource
## One level of a tower (see TowerDef.levels).

## Gold to upgrade to this level. Ignored for level 1.
@export var upgrade_cost: int
## Shown in the tower panel as "Next: ..." before buying this level.
@export var upgrade_desc: String
## The tower's full stats at this level, e.g. {"damage": 1, "atk_range": 80, "atk_cooldown": 1.4}.
## Keys the HUD knows how to show are in STAT_DISPLAY in ui/hud.gd.
@export var stats: Dictionary = {}
