# TASKS

How to use: tell your AI "Do T1." It follows the workflow in `CLAUDE.md`. Each task says what is wrong, what done looks like, and where to look. Where this file is unsure, the AI should investigate first and report before changing things.

## T1. Enemy hop loop — DONE
- **Problem:** if the player stands in certain spots, the Vault Grunt hops over and over and never reaches them.
- **Done when:** after 2 hops that do not land on a new ledge, the grunt stops hopping for about 3 seconds and walks toward the player instead. Then it may try again. Also re-add a test that a grunt chains from the low ledge up to the high ledge (it was removed because it only passed some of the time; make it reliable).
- **Look at:** `scripts/world/melee_chaser.gd` (`_chase`, `_hop`, `_within_hop_reach`).

## T2. Missing damage numbers
- **Problem:** not every source of damage shows pop-up text. The Fire mage's staff auto attack is one example.
- **Done when:** every hit that damages an enemy or the player shows a number, including projectiles, auto attacks, damage zones and anything over time. Crits stay bigger and gold.
- **First step:** find which damage paths skip the popup and report them before changing code.
- **Look at:** `CombatMath.pop_damage`, `scripts/combat/projectile.gd`, `weapon_auto_attack.gd`, `damage_zone.gd`, `training_dummy.gd`.

## T3. Enemy reaction delay
- **Problem:** enemies react instantly, so chasing feels robotic and ranged characters get no room to kite.
- **Wanted:** a very subtle reaction delay (roughly 0.15 to 0.3 seconds, with a little randomness) when an enemy first notices the player and when the player changes direction. It should be enough for a ranged hero to open distance and land an auto hit or two. It is a baseline to tune, not realism.
- **Done when:** the delay is an `@export` value on `EnemyBase` (so each enemy type can differ), defaults feel subtle, attack telegraphs are unchanged, and a test covers it.
- **Look at:** `scripts/world/enemy_base.gd`, `melee_chaser.gd`, `ranged_caster.gd`.

## Later (not yet)
- Use the full height of tall phones instead of black bars (arena and console would need to grow).
- Gear sprites on the rig sockets, after an art direction test.
