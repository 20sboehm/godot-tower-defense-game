class_name ResearchColumn
extends Resource
## One column of the research screen (a tower, the castle, or general upgrades). Saved as
## data/research/<id>.tres; columns are shown left to right by `order`.

@export var id: StringName
@export var label: String
@export var color: Color = Color.WHITE
@export var order: int = 0
## Names for the lanes when a row is split, e.g. ["Sniper", "Volley"], shown in the details.
@export var lane_names: Array[String] = []
## The column's upgrades. A tower column starts with the tower's unlock in row 1, and every other
## upgrade in it needs that unlock.
@export var nodes: Array[ResearchNode] = []
