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
3. **Targeting modes. Done (v0.2.7).** First, weakest (least health left; replaced "last" in v0.2.29), strongest (most health left) or closest,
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
paths cost the same at level 3 (the path choice); level 4 can differ. The numbers live in `data/towers/*.tres` (`TowerDef.paths`)
and are first guesses to tune in play.

At level 2, Upgrade opens a pop-up with a card per path: its sprite, description and the stats
it changes (better in green, worse in orange), and a Choose button that buys it (v0.2.26; before
that, two path buttons in the tower panel). Sniper and Focus switch the tower to the Strongest
target mode when picked.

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
| Archer (200) | 2 Better bows (100g): dmg 12, range 75, 0.77/s (level 1: range 65, 0.67/s) | **Sniper** (200g / 300g): fast arrows that steer onto the target and pass through other slimes (nothing blocks them, they can't miss), with a pixel trail, dmg 50 → 60, range 150 → 170, 0.5/s, armor pierce 5 → 10; level 4 adds a power shot (×3 damage every 3rd shot) | **Volley** (200g / 300g): narrow fan of 3 arrows, dmg 7, 1/s, pierce 1 → 2, range 80 → 85 (Sniper reaches 150 → 170) |
| Fireball (300; level 1: dmg 15, range 75, 0.4/s) | 2 Hotter flames (250g): dmg 25, range 85, 0.4/s | **Inferno** (300g / 500g): dmg 30 → 40, burn 20 → 40/s for 2s, fire patch 3 → 4s, range 90 → 95, 0.4 → 0.59/s | **Meteor** (300g / 500g): dmg 40 → 70, blast 55 → 70 (was 35), slows slimes 50% for 1 → 1.5s (was knockback until v0.2.18), range 100 → 110, 0.33/s |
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

**Still to do:** the kill gold numbers above. A wave clear pays a flat 100 again since v0.2.31 (80 in v0.2.25-v0.2.30;
`GameC.WAVE_CLEAR_GOLD`).

### Wave timing (v0.2.18)

- The next wave can be started as soon as the current one has finished spawning, with no bonus.
- After a clear, the next wave starts by itself after 30s (`GameC.WAVE_BREAK_TIME`); the wave
  label counts down.

## 8. RP and research

**Done (v0.2.18).**

### Earning RP

RP comes from progress, not kills, so replaying a level never turns into a grind.

**Reworked (v0.2.28): no stars; losses pay a little, wins pay a lot.**

- **1 RP the first time you clear each wave** of a level (`GameC.RP_PER_NEW_WAVE`). Losing or
  quitting still keeps the waves cleared so far.
- **First win pays a bonus** (`LevelDef.win_rp`): level 1 15 RP, level 2 20 RP. Replaying a
  won level pays nothing.
- The game says why RP is (or isn't) earned: a message at the top of the map at the start
  ("+1 RP for each wave you clear for the first time (wave 6 on), +15 RP for winning"), one per
  paying wave ("Wave 6 cleared: +1 RP (first time)"), and once per run when a replayed wave pays
  nothing. The win and loss panels break the RP down; level select shows the best wave and,
  on hover, the RP left to earn.
- Whole game: 8 + 15 + 10 + 20 = 53 RP. The tree costs 338 (no upgrade costs 1 RP: towers 5,
  10, 12, 15; levelled upgrades 2, 3, 4(, 5); others 4-8; capstones 10), so a run through the
  game buys about a sixth of it.
- Saves before version 4 (stars, cheaper research) are refunded and their RP worked out again
  from their best waves and wins. Versions 1-2 also lose their old unlocks; each cleared level
  counts as fully cleared.
- **Later:** a hard mode per level with its own first-win bonus.
- **v0.2.33:** Castle arrows are free from the start again (the early game was too hard; a
  bought one is refunded 4 RP). Level 1 bot, 2 runs each (Archer ranges 65/75, wave clear
  100 gold): no research loses on wave 6 (one run wave 5), earning 5 RP = Fireball. With
  Fireball every Fireball strategy also loses on wave 6, so wave 6 (15 green + 12 blue + 2
  tanks, all fast) is a wall that Fireball doesn't get past, and nothing more is earned.
- **v0.2.34:** starting gold 350 (was 250): an Archer plus its level 2 upgrade, or a Fireball,
  right away. Level 1 bot, 2 runs each: Archers only (no research) lose on waves 6-8, earning
  5-7 RP; with Fireball (5 RP) 7 of 8 Fireball runs win (castle 3-8 of 20), earning 23 RP. The
  "lose, buy Fireball, win" loop works in the bot. Sniper is the best Archers-only strategy
  (wave 8 both runs).
- **Open problem (v0.2.28 bot, level 1):** before winning, level 1 pays at most 7 RP (waves
  1-7). No research: every Archer strategy loses on wave 5 (4 RP; one Sniper run on wave 6).
  Fireball only (5 RP): every Fireball strategy also loses on wave 5-6. Castle arrows only
  (4 RP): Archers lose on waves 6-8. Fireball + Castle arrows (9 RP, more than a loss can
  pay): still loses on waves 6-7. So the bot can't win level 1 on what losses pay, and
  "lose, buy Fireball, win" doesn't work yet. Level 1 (or its early research) needs retuning.

### Research screen

`ui/menu_research.gd` builds the screen from `data/research/*.tres`: one `ResearchColumn` per
column (Archer, Fireball, Zap, Beam, Oven, Castle, General) holding `ResearchNode`s, which place
themselves by row and lane. Lines show requirements. **Reset** refunds everything (free respec).
It replaces the old Upgrades and Towers menus; tower unlocks are now research.

The starter tree (41 upgrades):

| Column | Upgrades |
|---|---|
| Archer (starts unlocked) | Quick draw +10% attack speed (x3; was Archer range +10% until v0.2.30); Sniper: Headhunter (power shot every 2nd), ★ Deadeye (power shots x4); Volley: Fuller quiver (+1 arrow), ★ Barbed arrows (+1 pierce) |
| Fireball | Unlock; Blast size +10% (x3); Inferno: Long burn (+2s patches), ★ Scorch (burning slimes take +20%); Meteor: Crater (+1s slow), ★ Aftershock (half-damage second blast) |
| Zap (needs Fireball, v0.2.26) | Unlock; Stun length +0.1s (x3); Storm: Wide arcs (+40 reach), ★ Thunderhead (+3 jumps); Overcharge: Lingering weakness (+1s), ★ Paralysis (+50% weakness) |
| Beam (needs Zap) | Unlock; Beam damage +10% (x3); Focus: Retained heat, ★ Meltdown (+40 max heat); Prism: Fourth facet (+1 beam), ★ Refraction (+20% each beam) |
| Oven (needs Beam) | Unlock; Heat reach +10% (x3); Forge (warmed towers +10% range); Bellows (heat waves 20% more often) |
| Castle (Castle arrows cost 2 RP since v0.2.26; before that the castle shot from the start) | Arrow damage, Fire rate, Castle health (x4 each); Arrows (x2), Range (x3), Masonry (+1 HP per wave); Burning arrows; ★ Second Wind |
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

**Volley rework (v0.2.21):** Volley keeps its narrow 12° fan and pierce but drops to range 70,
and level 4 costs 450. Damage per second at 60px (`tests/tower_dps.tscn`): Volley 22 → 34 vs
one tank, 22 → 101 vs 10 slimes; Sniper 12 → 24 either way. Level 1 bot, 3 runs each: with
normal gold every Archer strategy still dies on wave 6 (the gold wall). With 1,000 starting gold,
all-Volley loses on wave 12, all-Sniper on waves 6-7, and the Volley/Sniper mix wins all three.
The rule we keep: a mix of the two paths must beat either one alone.

**v0.2.22:** Volley level 4 keeps 3 arrows (pierce 2 does the work). At 60px it does 34 vs one
tank and 67 vs 10 slimes. With 1,000 starting gold all-Volley now loses on wave 8, the mix on
wave 7 and all-Sniper on wave 6, so the mix no longer beats Volley alone.

**v0.2.23:** Volley level 4 back to 300 gold, cooldown 0.8s, 7 damage at levels 3-4; Sniper 40 /
50 damage. Measured over 30s at 60px: Sniper 19 → 37 either way; Volley 20 → 26 vs one tank,
20 → 52 vs 10 slimes. Level 1 bot, 3 runs: normal gold, everything dies on waves 6-7. With
1,000 starting gold, all-Volley dies on wave 8, the mix on waves 7-8, all-Sniper on waves 6-7,
level-2-only on wave 7. The towers now sit where we want them against each other, but no build
survives waves 6-8 (60 blue slimes, then tanks with 30-slime escorts) against a 20 HP castle,
and the bot dies holding 400-600 unspent gold. Next: rework level 1's waves and gold rather than
tune the towers further.

**v0.2.24 (after play-testing):** Volley keeps range 100 at levels 3-4 instead of 70. Level 1
bot, 3 runs: normal gold, everything still dies on waves 6-7. With 1,000 starting gold the mix
wins 2 of 3 (castle 3 and 20 of 20 HP; the third run dies on wave 11), all-Volley dies on wave 12
every run, all-Sniper on waves 6-7, level-2-only on wave 7. The mix beats both paths alone again.

### Level 1 rework (v0.2.25)

Goal: a first try with Archers only fails (late, so it pays RP), the player unlocks Fireball
(3 RP), and then a good setup wins.

- **Waves:** 8 instead of 12, no boss, ramping smoothly: 6 green; 10 green; 6 green + 4 blue;
  10 blue; 16 blue; 15 green + 12 blue + 2 tanks; 28 blue + 1 healer + 3 tanks; 7 tanks + 22 blue
  + 1 healer. Slime HP per wave: 60, 100, 180, 300, 480, 910, 1510, 2130 (was up to 6,000).
- **Gold:** wave clear 100 → 80. Kill gold unchanged.
- **Archer:** level 1 fires every 1.5s (was 1.4), level 2 every 1.3s (was 1.2); Volley level 4
  every 1.0s (was 0.8).
- **Fireball** (it was too expensive and too short-ranged to rescue level 1): build 500 → 300,
  upgrades 400/500/700 → 250/300/500; level 1 15 damage every 2.0s (was 10 every 2.5s), level 2
  30 damage (one-shots blue slimes); Inferno 30 → 40 damage; ranges 60-90 → 75-110. Fireball's
  short range was the hidden problem: a blue slime walked through its reach in about 2.6s, so
  it got only a shot or two at each group, which a standing-target damage check doesn't show.
- **Saves:** a saved best wave is capped at the level's wave count (old saves had 12 on level 1).

Level 1 bot (3 runs, or 2 where noted):

| Setup | Result |
|---|---|
| Archers only, no research (all four Archer strategies) | all lose on wave 7, earning 12 RP |
| Two level-2 Archers + Fireball, only the Fireball unlock | 6 of 6 win, castle 2-7 of 20 |
| One level-2 Archer, then rush Fireball | 2 of 6 win |
| 12 RP: Fireball + head start 2 + castle health 4 + castle damage 3 (2 runs) | all win, no castle damage |
| 12 RP on castle upgrades only, Archers only (2 runs) | all win, castle 2-36 of 60 |

The bot's Fireball strategies now open with level-2 Archers, and it places each tower by its own
range. Open question: castle research is cheap (1 RP per level; 4 RP takes the castle from 20 to
60 HP), so it can carry level 1 without Fireball.

**v0.2.26:** castle arrows now need research (Castle arrows, 2 RP; every other castle upgrade
builds on it), towers unlock in order (Zap needs Fireball, Beam needs Zap, Oven needs Beam),
Sniper does 50 / 60 damage, green slimes have a health bar, and the path choice is a pop-up.
Without the free castle arrows, level 1 got harder (bot, 2 runs each): with no research every
strategy, Fireball builds included, loses on waves 5-6 (8 RP). Fireball plus Castle arrows
(5 RP) wins every Fireball run (castle 4-9 of 20); Fireball alone no longer does.

**v0.2.27:** Fireball fires every 2.5s at levels 1-2 and Inferno level 3 (was 2.0s), and level 2
does 25 damage (was 30), so blue slimes take two hits and Volley has cleanup to do. Every
multi-level research upgrade shows its numbers (now, next and every level) in the research
details and tooltip (`ResearchNode.number_format`); vague castle descriptions now give
per-level amounts. Level 1 bot, 3 runs: Fireball + Castle arrows only (5 RP) now loses on waves
6-7. A realistic second try with 8 RP (Fireball, Castle arrows, castle health x2, arrow damage
x1): two level-2 Archers + Fireball win 5 of 6 (castle 7-14 of 40), Archers alone lose on wave
7. The bot's Volley + Fireball builds lose on wave 7 with only 2 towers up, because it saves for
upgrades rather than building, so it doesn't yet say whether the combo works.

**Smarter bot (after v0.2.27):** the bot now buys by value: every option (the strategy's next
tower, or any upgrade) gets an estimated damage per second per gold, new towers get a bonus that
shrinks as it owns more (x2 with one tower, x1 with four), and it saves only when the next wave
pays for the best option and the castle wasn't hit. `--policy=order` keeps the old behaviour,
`--log` prints every purchase. Level 1 with the 8 RP second try, 3 runs each: Fireball builds
win 9 of 12 (old policy: 2 of 12), including Volley + Meteor 3 of 3; Archers alone still lose on
waves 7-8 either way.

**v0.2.30, Archer range:** decided the Archer is the plain tower you put down without much
thought; placement strategy comes with the later towers. But a level 2 Archer (100, 110 with
research) reached most of level 1 from the middle, out-reached Fireball and blurred the
Sniper's long range. Ranges now: level 1 65, level 2 75, Volley 80 → 85, Sniper 150 → 170.
Archer range research became Quick draw (+10% attack speed per level, same costs), so research
doesn't grow the coverage again. Archers lose damage from the shorter range (slimes stay in
reach for less time); the user will play-test before deciding what to give back. Level 1 bot,
Archers only, 2 runs each: no research still loses on wave 5 (was wave 5, one run wave 6);
with Castle arrows it now loses on waves 5-6 (was 6-8).

## Order of work

1. ~~Commit spruce-up and branch off to `rework`.~~ Done.
2. ~~Foundation: data Resources, ×10 numbers, status effects, targeting modes.~~ Done (v0.2.7).
3. ~~Paths for Archer, Fireball, Zap and Beam.~~ Done (v0.2.8, sprites v0.2.16).
4. ~~Castle arrow.~~ Done (v0.2.17), with research-only upgrades.
5. Economy, RP and research tree. ~~RP from progress, research tree, save conversion, 50% sell
   refund, wave timer~~ done (v0.2.18). Level 1 reworked (v0.2.25). Still to do: kill gold, level 2.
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
