# BUILD_STATUS — DSTLV

Last updated: Milestone 1.5 + Milestone 2 complete.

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

## Verified
- `godot --headless --path . --import` — clean.
- `godot --headless --path . res://tests/run_tests.tscn` — 71 passed, 0 failed, exit 0.
- `godot --headless --path . --quit-after 240` — no script errors.
- Rendered 720x1280 frames (Guardian, Fire, Fire cast, hit numbers) under Xvfb — no clipping or overlap in the HUD.

## Not verified
- Real-device frame rate (no GPU here; software render only).
- Android APK job has never run on a real runner.
- Touch feel (joystick curve, drop-through timing) needs a device playtest.

## Next milestone
- Chamber 1 scripted gatekeeper instance: 2-3 enemy archetypes, gear drops across the 10 slots, Power-Check boss, partial-sight shroud animation.
- Then: equipment/overlay UI wiring of the socket markers, and the HUD layout editor scaffolding.
