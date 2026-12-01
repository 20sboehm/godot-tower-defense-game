class_name EnemyDef
extends Resource
## One enemy type. Saved as data/enemies/<name>.tres.
##
## To add an enemy: add a GameC.EnemyType, a .tres in data/enemies/ with that type, and its
## scene. Basic slimes can use slime_base.gd directly with `enemy_type` set in the inspector.

@export var type: GameC.EnemyType
@export var label: String
## Empty for enemies that aren't finished yet; they can't be used in waves.
@export var scene: PackedScene
@export var hp: int
## Pixels per second along the path.
@export var speed: float
## Castle HP lost when this enemy reaches the castle.
@export var tower_damage: int
## Taken off every tower hit, down to 1 damage. Burning ignores it.
@export var armor: int = 0
## Tower hits absorbed completely before damage gets through. Burning ignores it.
@export var shield_hits: int = 0
## Can't be pushed back along the path (e.g. by Meteor fireballs). For bosses.
@export var knockback_immune: bool = false
@export var gold_award: int
@export var rp_award: int
