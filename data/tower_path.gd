class_name TowerPath
extends Resource
## One of a tower's two upgrade paths (see TowerDef.paths). Picked when upgrading past the
## tower's last shared level; the other path is locked until the tower is sold.

@export var name: String
## One or two short lines, shown in the tower panel while choosing.
@export_multiline var description: String
## Picking this path switches the tower to `target_mode` (the player can still change it).
@export var sets_target_mode: bool = false
@export var target_mode: Tower.TargetMode = Tower.TargetMode.CLOSEST
## The path's levels, first one first. Each lists the tower's full stats at that level.
@export var levels: Array[TowerLevel] = []
