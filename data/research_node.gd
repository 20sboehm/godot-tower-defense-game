class_name ResearchNode
extends Resource
## One upgrade in the research screen, bought with RP. Lives in a ResearchColumn.
##
## An upgrade can have several levels (costs has one entry per level). What it does is one of:
##   - a tower stat change: `tower`, `path`, `stat` and `add_per_level` / `mult_per_level`,
##     applied to the tower's stats on top of its level data (GameC.research_stats());
##   - a value per level in `values` (index 0 is the value without the upgrade), read with
##     GameC.research_value(), e.g. castle damage;
##   - a rule that game code checks with GameState.owns_research(id), e.g. Salvage.

@export var id: StringName
@export var label: String
@export_multiline var description: String
## Layout: row 1 is the top. A row can hold 1-3 upgrades side by side (`lanes`); `lane` is
## this one's position, 0 = left.
@export var row: int = 1
@export var lane: int = 0
@export var lanes: int = 1
## RP for each level, in order. Empty means it's owned from the start (e.g. the Archer).
@export var costs: Array[int] = []
## Upgrades that need at least one level first.
@export var requires: Array[StringName] = []
## Drawn with a gold border: the strongest upgrade at the end of a lane. (Players never see the
## word "capstone".)
@export var capstone: bool = false
## How the research screen shows this upgrade's number, with %s for it: e.g. "%s HP" for a
## value per level, or "+%s%% range" for a stat change (the number is the total bonus; percent
## for mult_per_level). Empty: the description alone explains it.
@export var number_format: String = ""

const ATTACK_SPEED: String = "atk_speed" ## A stat name that means attack speed (see stat_key())

@export_group("Tower stat")
@export var tower: GameC.TowerType = GameC.TowerType.NONE
## Which path it applies to (TowerDef.paths index), or -1 for every level of the tower.
@export var path: int = -1
@export var stat: String = ""
@export var add_per_level: float = 0
## +0.1 means +10% per level.
@export var mult_per_level: float = 0

@export_group("Values")
@export var values: Array[float] = []

func max_level() -> int:
	return maxi(costs.size(), 1)

func starts_owned() -> bool:
	return costs.is_empty()

## RP for the next level when at `lvl` (0 = not bought yet).
func cost_at(lvl: int) -> int:
	return costs[lvl] if lvl < costs.size() else 0

## The research screen's numbers line at `lvl` (0 = not bought): what it does now and at the
## next level. Empty without a number_format.
func effect_text(lvl: int) -> String:
	if number_format == "":
		return ""
	var now: String = _number_at(lvl) if lvl > 0 or not values.is_empty() else "none"
	if lvl >= max_level():
		return "Now: %s (max)" % now
	return "Now: %s     Next: %s" % [now, _number_at(lvl + 1)]

func _number_at(lvl: int) -> String:
	if not values.is_empty():
		return number_format % _num(values[mini(lvl, values.size() - 1)])
	var total: float = mult_per_level * lvl * 100.0 if mult_per_level != 0 else add_per_level * lvl
	return number_format % _num(total)

## 2.0 -> "2", 0.75 -> "0.75".
static func _num(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return String.num(value, 2)

## The tower stat this changes. `stat = "atk_speed"` is attack speed: it changes atk_cooldown.
func stat_key() -> String:
	return "atk_cooldown" if stat == ATTACK_SPEED else stat

## Applies this upgrade's stat change at `lvl` to a stat value, keeping whole numbers whole.
## Attack speed +10% per level shortens the cooldown to 1 / 1.1 of it, 1 / 1.2 at level 2, ...
func modify(value: Variant, lvl: int) -> Variant:
	if stat == ATTACK_SPEED:
		return float(value) / (1.0 + mult_per_level * lvl)
	var changed: float = float(value) * (1.0 + mult_per_level * lvl) + add_per_level * lvl
	return roundi(changed) if value is int else changed
