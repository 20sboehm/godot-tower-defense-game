# Rework plan

Status: **planned, not started.** Agreed on 2026-11-29. The work happens on the `rework` branch,
which was cut from `spruce-up` (v0.2.4). Brainstorming that led here is in
[upgrade_variety.md](upgrade_variety.md); this file is the plan we decided on.

All numbers below are starting points to tune in play, not final values.

## Goals

- Make upgrades interesting, both tower upgrades (gold) and permanent research (RP).
- Slow down RP: clearing level 1 once currently gives enough RP to unlock almost everything.
- Slow down gold: you shouldn't have thousands of gold so quickly.
- Add more enemies and a new tower.
- Give every attacking tower a choice of two upgrade paths. Paths are free, with no unlock.
- Make the castle shoot arrows, so it has upgrades too.

## Decisions so far

- **HP and damage ×10** to make room for small upgrades (+15%, armor, burn ticks).
- **Upgrades bundle several improvements**, and some upgrades have one clear focus (see
  [Upgrade design rules](#2-upgrade-design-rules)).
- **Two paths for Archer, Fireball, Zap and Beam.** Paths need no unlock.
- **The Oven stays as it is.** Paths don't fit it well.
- **The castle shoots arrows** and can be upgraded.
- **Healer slimes never come in groups.** Space them out so no healer is in range of another.
  A clump of healers is a boring damage check.
- **Gold and RP income come down a lot.** RP is earned from progress, not from kills.
- **Levels and waves get redone** once the new towers and enemies exist.
- **Manual abilities** (e.g. "Arrow Volley") are for later. See [Later](#later).

## Where the numbers stand (v0.2.4)

- **Gold:** a level 1 clear pays about 6,300 gold on top of the 250 starting gold. Wave 9 alone
  pays 1,060.
- **RP:** the same clear pays 2,195 RP. Unlocking all four towers costs 2,300 in total.
- **Healer RP:** each healer is worth 30 RP, six times a tank. Wave 9's 8 healers pay more RP
  than its 90 blue slimes.
- **The snowball:** the gold research upgrades multiply each other. Fully upgraded, starting gold
  is 3,400 (13.6×), each wave clear pays 600 and kills pay 2.4×, so level 1 pays about 24,000.
- **Tiny numbers:** HP and damage are small integers (green slime 1 HP, archer 1 damage, tank
  20 HP). Every upgrade has to be "+1" or a shorter cooldown, which is part of why upgrades feel
  flat.
- **Level 2 healer clumps:** wave 5 has 5 healers in a row and wave 9 has 16. These go away when
  the waves are redone.

## 1. Foundation (first)

1. **×10 HP and damage. Done (v0.2.6).** Every enemy's `hp`, every tower's `damage` and the
   healer's heal amount are ×10, bosses included. Balance is identical. Castle HP and the
   castle damage slimes deal (`tower_damage`) stay on the old scale.
2. **Status effect system. Done (v0.2.7).** `SlimeBase.apply_effect()` handles timed stun
   (what zap uses), slow and burn; re-applying keeps the strongest. Burn ticks every 0.5s, skips
   armor and shields, and blocks healing. Tower hits go through `take_damage(damage,
   armor_pierce)`, where `EnemyDef.shield_hits` absorbs whole hits and `EnemyDef.armor` takes
   damage off (down to 1). Slowed slimes are tinted blue, burning ones orange. Nothing uses
   slow, burn, armor or shields yet.
3. **Targeting modes. Done (v0.2.7).** First, last, strongest (most health left) or closest,
   per tower, in a Target row in the tower panel (click it, or T / Shift+T). New towers start on
   Closest, as before (`Tower.DEFAULT_TARGET_MODE`). The oven has no Target row.
4. **Data as Resources. Done (v0.2.5).** Towers, enemies and levels (with their waves) are
   typed Resources in `data/` (`TowerDef`, `TowerLevel`, `EnemyDef`, `LevelDef`, `WaveDef`,
   `SpawnPhase`), edited in the inspector and checked by `GameC` at startup. Permanent upgrades
   stay in `game_const.gd` until the research tree replaces them.

Save conversion moved to the economy step: it's only needed once RP changes scale.

## 2. Upgrade design rules

- **Most upgrades bundle two or three improvements**, e.g. "+20% damage, +10% range". Buying one
  should feel like a real step up, not one number ticking.
- **Some upgrades have one clear focus**, a single big change with a name, e.g. "Pierce +2" or
  "Fires 3 arrows". These are the memorable ones; aim for one per path.
- **Each path has its own role.** The two paths of a tower should answer different problems
  (single target or swarm, shields or armor), so the choice depends on the level and the wave.
- **The tower panel shows everything that changes**, and the green "old → new" values appear
  only while Upgrade is hovered (as it works now).

## 3. Tower paths

**Done (v0.2.8; sprites v0.2.16).** Levels 1–2 are shared. At level 3 you choose path A or B, and
each path has two levels (3 and 4). Choosing one locks the other until you sell the tower. Both
paths cost the same at each level. The numbers live in `data/towers/*.tres` (`TowerDef.paths`)
and are first guesses to tune in play.

In the tower panel at level 2, the two path buttons pick a path (hovering one describes it and
previews its stats; worse stats show in orange), then Upgrade buys it. Sniper and Focus switch
the tower to the Strongest target mode when picked.

**Path sprites: done (v0.2.16).** `tools/art/tower_sheet.py` draws six frames per path tower
(levels 1-2, path A 3-4, path B 3-4). Sniper is a slender slate-roofed tower, Volley the red-roofed
one; Inferno an obsidian pillar with lava, Meteor a molten rock in claws; Storm a coil with
antennas, Overcharge a heavy caged coil; Focus one big crystal with gold lens rings, Prism three
crystals.

| Tower | Path A | Path B |
|---|---|---|
| Archer | **Sniper**: long range, heavy hits, aims at the strongest slime, ignores armor | **Volley**: fast multi-arrow spread; shreds swarms and shields |
| Fireball | **Inferno**: leaves burning ground; burning slimes can't be healed | **Meteor**: big, slow blast that knocks slimes back along the path |
| Zap | **Storm**: more chain jumps, longer jump distance | **Overcharge**: longer stun; stunned slimes take +50% damage |
| Beam | **Focus**: damage ramps up the longer it holds one target (boss killer) | **Prism**: splits into 2–3 beams |
| Oven | No paths. Stays as it is. | |

Inferno makes healers a counterplay question instead of a damage race.

### What was built (v0.2.8)

| Tower (cost) | Shared levels | Path A, levels 3 / 4 | Path B, levels 3 / 4 |
|---|---|---|---|
| Archer (200) | 2 Better bows (100g): dmg 12, range 100, 0.83/s | **Sniper** (200g / 300g): fast arrows that steer onto the target and pass through other slimes (nothing blocks them, they can't miss), with a pixel trail, dmg 30 → 40, range 160 → 180, 0.5/s, armor pierce 5 → 10; level 4 adds a power shot (×3 damage every 3rd shot) | **Volley** (200g / 300g): 3 arrows, dmg 8 → 10, 1/s → 1.43/s, pierce 1 → 2 |
| Fireball (500) | 2 Hotter flames (400g): dmg 20, range 65, 0.45/s | **Inferno** (500g / 700g): burn 20 → 40/s for 2s, fire patch 3 → 4s, 0.5 → 0.59/s | **Meteor** (500g / 700g): dmg 40 → 70, blast 55 → 70 (was 35), slows slimes 50% for 1 → 1.5s (was knockback until v0.2.18), 0.33/s |
| Zap (350) | 2 Capacitors (250g): chain 4, 0.33/s | **Storm** (450g / 600g): chain 7 → 10, chain reach 160 → 200 (was 120), dmg 15 | **Overcharge** (450g / 600g): stun 1.0 → 1.5s, stunned slimes take +50% → +100% damage, dmg 20 → 25 |
| Beam (1100) | 2 Focusing lens (650g): range 80, 5/s | **Focus** (1000g / 1400g): dmg 15 → 20, +10 → +20 per second held, up to +20 → +40 | **Prism** (1000g / 1400g): 2 → 3 beams on different slimes, dmg 10 → 15 |

Fire patches and burning slimes are drawn as crisp pixel flames (`PixelFire`, v0.2.18).

## 4. Castle arrow

- The castle fires an arrow at the slime nearest to it, like a weak level 1 archer with a bit
  more range. It covers the end of the path and gives early waves some defense, which also lets
  starting gold be lower.
- Its upgrades are another place for variety, e.g. a second arrow, burning arrows (cancel
  healing), longer range, slowing arrows, a big shot every few seconds.
- **Decided: research (RP) upgrades only, for now.** No in-level castle upgrades.

**Done (v0.2.17).** The castle (`entities/game/castle.gd`) shoots arrows at the slimes furthest
along the path, one per arrow. It starts at 10 damage, 0.6 shots/s, range 90, 1 arrow. Four RP
upgrades in the upgrade menu raise that: Castle Arrow Damage (up to 40), Castle Fire Rate (up to
1.3/s), Castle Range (up to 150) and Castle Arrows (up to 3 at once). The upgrade menu is now
four columns wide to fit them. When the research tree replaces the upgrade menu, these become
castle nodes there, alongside the rule-changing ones (burning or slowing arrows, a big shot every
few seconds).

## 5. New tower: Tar Pot

The missing role is slowing slimes down. The Tar Pot lobs tar that slows slimes.

- **Sticky**: stronger, longer slow; leaves tar puddles on the path.
- **Flammable**: tarred slimes take extra fire damage and the burn spreads between them. Combos
  with Fireball (and the castle's burning arrows).

Alternative if slowing doesn't feel right: a **Gold Mine** that pays gold at each wave clear,
with Interest and Bounty paths. It fits the tighter economy (invest now or defend now).

## 6. New enemies

Each one is designed to make a particular path worth picking.

| Enemy | Behavior | Rewards | Punishes |
|---|---|---|---|
| **Splitter** | Splits into 3 small slimes when it dies | Meteor, Inferno, Volley | — |
| **Armored slime** | Flat damage reduction on every hit | Sniper, Focus | Volley, Prism |
| **Bubble slime** | A shield soaks up the first few hits, however strong | Volley, Prism, Storm | Sniper |
| **Hopper** | Jumps forward now and then; can't be hit mid-air; breaks the beam's lock | Storm, area damage | Beam |
| **Brood mother** | Slow; drops green slimes as it walks | Area damage | — |
| **Gold slime** | Rare and fast; pays a lot of gold if caught | — | — |

Start with the Splitter and the armored/bubble pair. Armored and bubble slimes together force a
real choice between the two archer paths.

## 7. Gold

Target: about **2,700 gold** for a level 1 clear (start + kills + wave clears) instead of about
6,500.

- **Kill gold, mostly cut on the swarm slimes:**

  | Slime | Now | Proposed |
  |---|---|---|
  | Green | 5 | 2 |
  | Blue | 10 | 3 |
  | Black | 10 | 3 |
  | Tank | 15 | 10 |
  | Healer | 20 | 10 |
  | Ice | 25 | 12 |

- **Wave clear award:** 25 + 5 × the wave number, instead of a flat 100.
- ~~Remove the gold research upgrades~~ Done (v0.2.18); Head start (+100 gold, x2) replaces them.
- **Selling refunds 50%** (v0.2.18); the Salvage research raises it to 80%. (A same-wave full
  refund was dropped: it let you place a tower near the spawn early and move it later for free.)

**Still to do:** the kill gold and wave clear numbers above. Today a wave clear pays a flat 100
(`GameC.WAVE_CLEAR_GOLD`).

### Wave timing (v0.2.18)

- The next wave can be started as soon as the current one has finished spawning, with no bonus.
- After a clear, the next wave starts by itself after 30s (`GameC.WAVE_BREAK_TIME`); the wave
  label counts down.

## 8. RP and research

**Done (v0.2.18).**

### Earning RP

RP comes from progress, not kills, so replaying a level never turns into a grind.

- **2 RP the first time you clear each wave** of a level (`GameC.RP_PER_NEW_WAVE`). Losing or
  quitting still keeps the waves cleared so far.
- **Stars per level:** clear it, keep the castle at 50% HP or more, take no castle damage. Each
  star pays 5 RP the first time (`GameC.RP_PER_STAR`). Stars show on the win panel and the
  level select.
- All stars on both levels is about 75 RP; the whole tree costs about 140, so choices matter.
- Old saves (versions 1-2) lose their upgrades, unlocks and RP; each cleared level counts as
  fully cleared instead and pays its wave RP.
- **Later:** a hard mode per level with its own stars.

### Research screen

`ui/menu_research.gd` builds the screen from `data/research/*.tres`: one `ResearchColumn` per
column (Archer, Fireball, Zap, Beam, Oven, Castle, General) holding `ResearchNode`s, which place
themselves by row and lane. Lines show requirements. **Reset** refunds everything (free respec).
It replaces the old Upgrades and Towers menus; tower unlocks are now research.

The starter tree (41 upgrades):

| Column | Upgrades |
|---|---|
| Archer (starts unlocked) | Archer range +10% (x3); Sniper: Headhunter (power shot every 2nd), ★ Deadeye (power shots x4); Volley: Fuller quiver (+1 arrow), ★ Barbed arrows (+1 pierce) |
| Fireball | Unlock; Blast size +10% (x3); Inferno: Long burn (+2s patches), ★ Scorch (burning slimes take +20%); Meteor: Crater (+1s slow), ★ Aftershock (half-damage second blast) |
| Zap | Unlock; Stun length +0.1s (x3); Storm: Wide arcs (+40 reach), ★ Thunderhead (+3 jumps); Overcharge: Lingering weakness (+1s), ★ Paralysis (+50% weakness) |
| Beam | Unlock; Beam damage +10% (x3); Focus: Retained heat, ★ Meltdown (+40 max heat); Prism: Fourth facet (+1 beam), ★ Refraction (+20% each beam) |
| Oven | Unlock; Heat reach +10% (x3); Forge (warmed towers +10% range); Bellows (heat waves 20% more often) |
| Castle (starts owned) | Arrow damage, Fire rate, Castle health (x4 each); Arrows (x2), Range (x3), Masonry (+1 HP per wave); Burning arrows; ★ Second Wind |
| General | Scout (next 2 waves); Interest (5% of unspent gold, up to 100); Salvage (80% sell refund); Head start (+100 gold, x2) |

Upgrades that change tower stats are pure data (`tower`, `path`, `stat`, add/mult per level).
Values per level (castle, head start) are data too. The rest are rules checked in code with
`GameState.owns_research()`.

**Later:** combo upgrades between neighboring columns (e.g. Conductive for Fireball + Zap);
Early Call, a bonus for starting waves early.

## 9. Waves and levels

Redo both levels after the new towers and enemies are in.

- **Healers never come in groups.** Space them so none is in another's heal range (healers move
  at 35 px/s with a 90 px heal radius, so 3s+ apart in the same lane).
- Each wave should test one thing (a swarm, armor, shields, speed) and preview it gently before
  the hard version, like level 2's wave 3 previews the wave 4 swarm.
- Mix enemy types so that one path per tower isn't always the right answer.

## Balance testing

`tests/balance_bot.tscn` plays levels with scripted strategies (see README). First results
(v0.2.18, 2 runs each; the bot saves for upgrades and places towers by path coverage):

- **Fresh start (no research), level 1:** only all-Volley wins. Every other strategy, including
  all-Sniper and level-2-only Archers, dies on waves 5-7. Wave 6 (60 slimes) is the wall: by
  then a player has had about 1,000 gold in total, and only Volley's piercing fan keeps up.
- **Fresh start, level 2:** every strategy loses wave 1. Five ice slimes deal 25 castle damage
  against 20 HP, and 250 gold buys one Archer. Players need castle research first.
- **Everything researched:** every strategy wins level 1 easily (60 castle HP plus castle
  arrows). On level 2, Volley, Meteor and the mixed build win; Inferno, Storm, Overcharge,
  Focus, Prism and level-2-only lose on waves 9-10; Sniper is a coin flip.

Takeaways for the balance pass: Volley needs a nerf (pierce and fan together), Sniper needs to
cope with swarms or have waves that reward it, the early waves are too tight on gold while later
gold is too loose, and level 2's opening needs to be survivable without research.

## Order of work

1. ~~Commit spruce-up and branch off to `rework`.~~ Done.
2. ~~Foundation: data Resources, ×10 numbers, status effects, targeting modes.~~ Done (v0.2.7).
3. ~~Paths for Archer, Fireball, Zap and Beam.~~ Done (v0.2.8, sprites v0.2.16).
4. ~~Castle arrow.~~ Done (v0.2.17), with research-only upgrades.
5. Economy, RP and research tree. ~~RP from progress, research tree, save conversion, 50% sell
   refund, wave timer~~ done (v0.2.18). Still to do: the gold numbers (kill gold, wave clear).
6. Splitter and the armored/bubble pair.
7. Tar Pot.
8. Redo the waves for both levels.

## Later

- **Manual abilities**, e.g. "Arrow Volley" (click to rain arrows on an area, then a cooldown).
  More upgrade variety: research could unlock and improve them.
- **A new level.**
- **Frost boss.** `SLIME_BOSS_TWO` ("Frozen Monstrosity") is in the data but has no scene yet.
- **More enemies** from the list above (Hopper, Brood mother, Gold slime).
- **Hard mode** per level.
- **Oven paths**, if a good idea comes along.
- **Sound.** The game has none yet. It needs sound effects (each tower's attack, hits, slime
  deaths, the castle taking damage, UI clicks, wave start, win and loss) and probably music, plus
  volume settings in the settings menu.

## Visual fixes

These don't block the rework, but they need doing at some point.

- **Zap chain lightning** looks rough. Redo it in the pixel style, e.g. a jagged bolt that
  flickers briefly between each pair of slimes in the chain.
- **Beam** looks rough too. It needs a better line (core plus glow, pixel-sized) to go with the
  contact particles it already has.
- **Range circle.** The pale white circle shown for a tower's range (while placing or selecting
  one) doesn't fit the art. Try a pixel-art outline, e.g. a dashed or dotted ring in the UI
  colors with a very faint fill.

Code: `entities/projectiles/zap.gd`, `entities/projectiles/beam.gd`, and the range circle's
`draw_circle(... RANGE_COLOR)` calls in `globals_and_resources/game_manager.gd`. Sprites come from
`tools/art/projectile_sheets.py`.

## Open questions

- Tar Pot or Gold Mine as the new tower?

## Implementation notes

- **Data:** towers, enemies and levels are Resources in `data/`; `GameC` loads them and still
  holds `upgrade_data`. Paths plug into `TowerDef` (`stats()`, `upgrade_cost()`, `max_level()`)
  and `Tower.stat()`.
- **Targeting:** `Tower.get_target()` in `entities/towers/tower_base.gd` picks every target.
  "First" can use the slime's `progress` along the path (`SlimeBase` extends `PathFollow2D`).
- **Status effects:** `SlimeBase` has one timed effect today (`is_zapped` + `ZapTimer`). Healing
  goes through `SlimeBase.heal()`, which is where "burning can't be healed" hooks in.
- **Economy:** kill gold and RP are awarded in `game_manager.gd` (enemy killed, wave cleared,
  level won); `LevelState.earned_rp` is banked when the level ends.
- **Tower panel:** `ui/hud.gd` builds stat rows from `STAT_DISPLAY` and previews the next level
  while Upgrade is hovered. At level 3 it would show two upgrade buttons, each with its own
  preview.
- **Tests:** extend `tests/smoke_test.tscn` so every path, the castle arrow and each new enemy
  gets exercised.
