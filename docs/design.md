# Halvern Rift: implementation notes

This file maps the design guide (an unofficial, 37-page plan for a Godot 4
open-world rescue game) onto the code in `game/`. The guide stays the source of
truth for rules and numbers; this file records what is built, where it lives,
and what is still only data.

## Names

The guide is written around an existing animated franchise. The game ships
with original stand-in names and designs so that nothing in the repository
reproduces those characters, names or look. Rules, level order, move lists and
numbers follow the guide unchanged.

| Role in the guide | Stand-in in the game |
| --- | --- |
| Hero (lead, level 1) | Jax |
| Cousin, spell user (level 3) | Tess |
| Grandfather, ranger (level 6) | Grandpa Hal |
| Absorber (level 12) | Dax |
| Ranger partner (level 21) | Orin |
| Home city | Halvern |
| Transformation device | the device (not named) |
| Family motorhome | the Rig |
| "Ultimate" forms | "Apex" forms |
| 75 alien forms | 75 original forms (Cinder L1, Fourfold L2, Velocis L3, Facet L4, Synapse L5, Howler L6 … Paradox L75) |

`tools/gen_forms.py` holds the full roster table: level, family, colours,
filters, five move names, rule, visual cue and acceptance test for every form.

## Milestones

| Milestone | Status |
| --- | --- |
| M0 Greybox: movement, camera, transform, charge, saves, settings | Built |
| M1 First playable: chapter 01 "The stranded bus" | Built, both routes |
| Content validator (forms, allies, missions) | Built (`Content.validate()`) |
| M2+ Districts, streaming, chapters 02–15 | Data only (`missions.json`) |
| Blender pipeline, audio, Windows export | Not started |

## Core rules (guide → code)

| Rule | Value | Code |
| --- | --- | --- |
| Level from XP | `clamp(1 + xp / 100, 1, 78)` | `scripts/core/progression.gd` |
| XP source | only `GameState.grant_reward(id)`; each id pays once, replays give a medal | `scripts/autoload/game_state.gd` |
| Charge | 100 max; enter 10, swap 8, revert free; drain 1/s (+2 while travelling); recover 8/s after 2 s; at 0 forced revert and 8 s lockout; warning at 15 | `scripts/core/charge_meter.gd` |
| Focus | 100 per ally; shield −8/s; active +10/s, bench +5/s; assist costs 25 with a 12 s cooldown | `scripts/core/focus_pool.gd` |
| Move slots | primary and travel at the form's level, utility L+1 (5 charge, 3 s), secondary L+2 (10, 5 s), burst L+3 (25, 20 s shared) | `scripts/abilities/ability_runner.gd` |
| Transform | 0.45 s sequence, body swap at 0.18 s; refused if the body will not fit | `scripts/actors/player.gd` |
| Defence | dodge immunity 0.22 s; hit protection 0.45 s | `scripts/actors/player.gd` |
| Scout enemy | 30 HP, 0.6 s wind-up, 8 damage, at most 2 committed | `scripts/actors/scout.gd` |
| Burn | 2/s for 3 s, up to 3 stacks; water clears | `scripts/actors/player.gd` |
| Saves | temp → validate → `.bak` → promote; checksum; schema migration 0→1; newer schema left untouched; 3 manual slots and rotating autosave `auto_a`/`auto_b` | `scripts/autoload/save_service.gd` |

## Chapter 01: The stranded bus

A tour bus hangs on a raised bridge leaf over the canal. Every objective has a
powers route and a manual route, so a player with any form or ally can finish.

| Objective | Powers route | Manual route | Reward id |
| --- | --- | --- | --- |
| 01 Cut tram power | Cinder fire bolts break both fuse caps | Hold interact on the west breaker | `reward.bus.cut_power` |
| 02 Open and brace | Cinder melts the latch seam; Fourfold double jab on the support pad | Latch lever on the maintenance ledge; winch | `reward.bus.brace` |
| 03 Escort | Tess holds a shield over the walkway | Canopy lever extends a cover | `reward.bus.escort` |
| 04 Race the line | Velocis timed circuit, three gates in 20 s | Untimed route pad | `reward.bus.race` |
| 05 Stop the sentry | Facet raises a crystal on the reflector pad | Reflector crank | `reward.bus.sentry` |

Finishing reaches 500 XP (level 6), unlocks Grandpa Hal and discovers the canal
bus stop. One side rescue (`side.kiosk_worker`, +25 XP) sits north of the
canal. The director is `scripts/missions/stranded_bus.gd`; the props are in
`scripts/world/props/`; the layout is built in `scripts/world/game_world.gd`.

## Forms in play

Fully implemented (all five slots): Cinder, Fourfold, Velocis, Facet, Synapse.
Howler has primary and travel. Every other move is listed with its data and
shown as unavailable in the field guide until its executor exists. The
validator reports the count of unimplemented executors rather than hiding them.

## Not measured

Performance targets in the guide (frame rate on low-end PCs, memory budgets)
have not been measured. The greybox runs in the Compatibility renderer with
primitive bodies, but no figure here is a measurement.
