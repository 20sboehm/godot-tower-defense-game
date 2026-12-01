# Upgrade variety: ideas

Status: **ideas, not started.** Written 2026-11-29 while modernizing the game on the `spruce-up` branch.
The decided version of these ideas is in [rework_plan.md](rework_plan.md). Since v0.2.5, tower,
enemy and level data live in `data/` as Resources, so mentions of `t_data` below are out of date.

## Where things stand today

The game has two upgrade systems, and both are fairly linear:

- **In-level tower upgrades.** Each tower has one fixed path of 3–4 levels, defined in
  `GameC.t_data[...]["lvl_data"]` (`globals_and_resources/game_const.gd`). Bought with gold.
- **Permanent RP upgrades.** Four numbers (start gold, wave clear award, kill award multiplier,
  castle health) in `GameC.upgrade_data`, plus tower unlocks (`unlock_rp_cost` in `t_data`).
  Bought with research points between levels.

Mechanics that ideas below build on: the oven warms nearby towers (faster attacks, removes
frost), ice slimes freeze towers, zap stuns and chains, arrows pierce, the beam holds on one
target, healers heal nearby slimes, and every tower currently targets the closest slime.

## Tower upgrades (within a level)

### 1. Branching paths

After level 2, each tower picks one of two specializations. This is the biggest variety win:
the same tower plays differently between runs.

| Tower    | Branch A | Branch B |
|----------|----------|----------|
| Archer   | **Sniper**: long range, high damage, targets the strongest slime | **Volley**: fires 3 arrows in a spread |
| Fireball | **Inferno**: leaves a burning patch on the path | **Meteor**: bigger blast, slower attacks |
| Zap      | **Storm**: more chain jumps | **Overload**: longer stun; stunned slimes take extra damage |
| Beam     | **Focus**: damage ramps up the longer it stays on one target (counters tanks and bosses) | **Prism**: splits into two beams |
| Oven     | **Forge**: warmed towers also deal +1 damage | **Furnace**: the heat wave also damages slimes |

### 2. Targeting modes

A per-tower choice of **first** (furthest along the path), **last**, **strongest** or
**closest**. Cheap to build, makes placement and tower roles matter more. Could be free, or a
permanent RP unlock.

### 3. Status effects that combine

- **Frozen**: an ice-themed archer or beam upgrade slows slimes; frozen slimes **shatter** for
  bonus fireball damage.
- **Burning**: damage over time that also **cancels healing**, a direct answer to healer slimes.
- **Wet/charged**: zap chains jump further between slimes standing in a fireball's burning patch.

These reward mixing tower types instead of building only the strongest one.

### 4. Tower adjacency

The oven already buffs neighbors; more towers could have small auras:

- **Watchtower**: +range to nearby towers.
- **Shrine**: nearby towers can't be frozen by ice slimes.

Placement becomes a puzzle rather than "put the best tower near the path".

## Permanent upgrades (research points)

### 5. Per-tower research

Spend RP on a specific tower type. Examples: "Archers start at level 2", "Fireball blast
+20%", "Zap: first chain jump is free". Gives a reason to master favorite towers across runs.

### 6. Rule-changing upgrades

Instead of only "+10% gold", upgrades that change how you play:

- **Interest**: earn 5% of unspent gold at each wave clear (rewards saving).
- **Refund**: selling returns 100% during the first wave after placing.
- **Second wind**: the castle survives one fatal hit per level.
- **Early call**: starting the next wave before the current one ends gives bonus gold.

### 7. Starting perks

Unlock a set of perks with RP, then pick **one** before each level: a free archer, +1 castle
HP per wave, slimes worth +1 RP, and so on. Adds variety without making the game strictly
easier.

## Within a single run

### 8. Wave rewards

After certain waves, choose one of three random boons, e.g. "All zap towers +1 chain this
level" or "Next 3 towers cost 50%". Roguelike variety on top of the existing level structure.

## Suggested order

1. **Branching paths (#1).** Most variety for the effort.
2. **Targeting modes (#2).** Cheap quality-of-life win.
3. **Burning cancels healing (#3).** One status combo that answers an existing annoyance.

## Implementation notes

- **Branching data**: `lvl_data` could gain a `branches` section per tower, e.g. levels 1–2
  shared, then `"branches": {"sniper": {3: {...}, 4: {...}}, "volley": {...}}`. Towers would
  store their chosen branch; `Tower.stat()` and `GameC.tower_stats()` would read from it.
- **Tower panel**: `ui/hud.gd` already builds stat rows from `STAT_DISPLAY` and previews the
  next level while Upgrade is hovered. At a branch point it would show two upgrade buttons
  instead of one, each with its own hover preview.
- **Targeting**: `Tower.get_target()` in `entities/towers/tower_base.gd` is the single place
  that picks a target; a mode setting would switch its sort. "First" can use the slime's
  `progress` along the path (`SlimeBase` extends `PathFollow2D`).
- **Status effects**: `SlimeBase` already has a timed effect (`is_zapped` + `ZapTimer`);
  burning and frozen would follow the same pattern. Healing goes through `SlimeBase.heal()`,
  which is where "burning cancels healing" would hook in.
- **New RP upgrades**: anything that is a number can be added to `GameC.upgrade_data` and the
  upgrade menu picks it up automatically. Rule-changing upgrades also need a hook in
  `game_manager.gd` (wave clear, sell) or `castle.gd` (second wind).
- **Testing**: `tests/smoke_test.tscn` plays both levels with every tower type; extend it
  when a branch or mode is added so each one gets exercised.
