class_name TowerLevel
extends Resource
## One level of a tower (see TowerDef.levels and TowerPath.levels).

## Gold to upgrade to this level. Ignored for level 1.
@export var upgrade_cost: int
## Shown in the tower panel as "Next: ..." before buying this level. Keep it short.
@export var upgrade_desc: String
## The tower's full stats at this level, e.g. {"damage": 10, "atk_range": 80, "atk_cooldown": 1.4}.
## Keys the HUD knows how to show are in STAT_DISPLAY in ui/hud.gd.
@export var stats: Dictionary = {}
## Frame of the tower's sprite sheet to show at this level. -1 means the level number - 1.
@export var sprite_frame: int = -1
