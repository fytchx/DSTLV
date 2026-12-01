# BUILD_STATUS — DSTLV

Last updated: Milestone 3 complete (combat juice, enemy archetypes, loot & bag sheet).

## Done

### Milestone 1 — Project skeleton & greybox HUD
- Godot 4.3 portrait project (720x1280, `canvas_items` stretch, GL-Compatibility).
- 65/35 split: combat viewport `0..832`, action console `832..1280`.
- Floating 360° joystick (snaps to thumb, keeps tracking outside its rect).
- `1x2x3` staircase hotbar, 6 ACTIVE slots only (3 bottom / 2 middle / 1 top).
- Keyboard fallbacks: A/D + arrows to move, Space to jump, 1-6 abilities, Q spec switch, T auto-target, P passives.
- GitHub Actions: headless import, behaviour tests, 120-frame scene run, Android debug APK artifact.

### Milestone 1.5 — Vertical platforming & Skeleton2D rig
- One-way platforms on physics layer 4 (`one_way_platforms`), `one_way_collision = true`, two elevated ledges.
- Joystick-up jump (`joy.y <= -0.60` while grounded) alongside the JUMP button and Space.
- Drop-through (`joy.y >= 0.65` or S/Down) disables layer 4 for 0.20 s and nudges y + 2.
- `scenes/player/player_rig.tscn`: Skeleton2D + Bone2D chain `Hip -> Torso -> Head`, `Arm_L/R`, `Leg_L/R`, greybox Polygon2D limbs, Marker2D sockets `Helm`, `Chest`, `Cloak`, `MainHand`, `OffHand`.
- `scripts/player/procedural_animator.gd`: idle breathing bob, velocity-scaled run stride, air tuck/extension, Tween melee arc scaled by effective APS, cast raise, shoot snap, hurt recoil, Iron Fortress shield guard, per-spec weapon/shield loadout.
- Rig flips with `scale.x = ±1`; the collision shape is a sibling so physics is untouched.

### Milestone 2 — Combat engine & playable slice specs
- `StatBlock` resource: max_hp, armor, strength, intellect, stamina, haste, crit_chance, fire_res, phys_res, move_speed + universal Haste (`effective_aps`, `effective_time`, `effective_gcd` with 0.75 floor, `effective_cooldown` when `haste_reduces_cd`).
- `WeaponAutoAttack`: damage range, APS, range in tiles (64 px), damage school, `is_ranged`. Melee swings while moving; ranged freezes its timer while `velocity != Vector2.ZERO`; both pause during casts; auto-target nearest or fire along facing when the HUD toggle is off; ranged attacks spawn projectiles.
- `PlayerCombat`: spec switching, Rage/Mana, Heating Up charges, GCD, cooldowns, casts (rooted when `can_cast_while_moving == false`), buffs (Iron Fortress, Battle Shout, Arcane Barrier absorb, Combustion), death + respawn.
- Data-driven specs in `data/specs.json` (loaded by `SpecCatalog`): Guardian and Fire with 6 abilities each and passives text.
- Training dummy with health bar, interruptible telegraphed swing, floating damage numbers, damage zones (Flamestrike) and projectiles.
- HUD: HP / resource bars, Heating Up pips, cast bar, buff chips, weapon + attack-mode readout, cooldown sweeps on every slot, spec switcher, auto-target toggle, Passives & Effects overlay, ability-failure toasts, death overlay.
- `tests/run_tests.tscn`: 71 headless behaviour checks (rig, platforms, joystick jump, drop-through, facing flip, Haste formulas, auto-attack movement rules, targeting, abilities, cooldowns, spec switch, casts, interrupt, guard, mana regen, animation triggers).

### Milestone 3 — Combat juice, enemy archetypes, loot & bag sheet
- `CombatFeedback` autoload (`scripts/combat/combat_feedback.gd`): `hit_stop(duration)` drops `Engine.time_scale` to 0.05 and restores it from a `create_timer(..., true, false, true)` that ignores time scale; crits stop 0.04 s, Shield Slam / Fireball 0.06 s. Also the shake bus (`shake_requested`).
- `ShakeCamera` on the arena `Camera2D`: quadratic-falloff directional offset + roll, wired to the bus (small bumps on any weapon hit, bigger on crits, jolts on damage taken), always settles back to exactly zero.
- `DamageNumber`: randomized upward arc with gravity, crits spawn 1.5x and gold then settle, smooth fade, optional text override for pickup toasts.
- `EnemyBase` (`scripts/world/enemy_base.gd`) on the procedural rig + `StatBlock`-style armour: above-head HP bar, name, interruptible cast bar, white modulate hit flash, aggro marker, DOWN state with respawn timer, loot drop on death. Contract shared with the dummy (`is_alive`, `is_casting`, `cast_progress`, `interrupt_cast`, `take_damage`).
- `MeleeChaser` (Vault Grunt, `scenes/enemies/melee_chaser.tscn`): slow patrol, 300 px aggro, chase across platforms (jumps when the player is above), 0.5 s telegraphed cleave on an attack timer.
- `RangedCaster` (Ley-Acolyte, `scenes/enemies/ranged_caster.tscn`): holds a 180-300 px band, 1.4 s interruptible cast bar, fires a slow dodgable shadow bolt (`Projectile.hostile`).
- Both archetypes sit in `scenes/main.tscn` next to the passive Training Dummy; they respawn 4-5 s after death.
- Loot: `LootItem` (slot, rarity, bonuses, weapon DPS), `LootTable` (uncommon/rare rolls over STR/INT/STA/ARM/HASTE/CRIT), `LootPickup` (bounces on the floor, magnets at 112 px, pops a toast) — 1-2 drops per kill.
- `Inventory` node on the player: bag + 5 equipped slots + gold, sums bonuses and pushes them into `PlayerCombat.set_gear()`; `_apply_gear()` re-derives stats, max HP and weapon DPS per swing.
- `BagOverlay` + "BAG / STATS" console-header button (B key, X / Esc to close): live HP, Armor, Strength, Intellect, Haste %, Crit %, Weapon DPS, Speed; equipped rows; scrollable bag list where tapping a row equips it and the sheet redraws.
- `tests/run_tests.tscn`: 105 headless behaviour checks, adding hit-stop recovery, camera shake, chaser aggro/telegraph/damage, caster cast + Warrior interrupt, death loot drops + respawn, pickup magnetization, stat recalculation on equip/unequip and the bag overlay toggle.

## Verified
- `godot --headless --path . --import` — clean.
- `godot --headless --path . res://tests/run_tests.tscn` — 105 passed, 0 failed, exit 0 (three consecutive runs).
- `godot --headless --path . --quit-after 1200` — no script errors with both archetypes aggressive.
- Rendered 720x1280 frames under Xvfb (archetypes fighting, crit number + coins on the floor, bag sheet, equipped sheet) — labels, cast bars and the overlay do not overlap.

## Not verified
- Real-device frame rate (no GPU here; software render only).
- Android APK job has never run on a real runner.
- Touch feel (joystick curve, drop-through timing) needs a device playtest.

## Next milestone
- Chamber 1 scripted gatekeeper instance: handcrafted 2x-screen layout, partial-sight shroud, Power-Check boss using the Milestone 3 archetypes and loot tables.
- Then: gear sprites parented to the rig sockets, on-use trinket effects, and the HUD layout editor scaffolding.
