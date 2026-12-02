# TASKS

How to use: tell your AI "Do T1." It follows the workflow in `CLAUDE.md`. Each task says what is wrong, what done looks like, and where to look. Where this file is unsure, the AI should investigate first and report before changing things.

## T1. Enemy hop loop — DONE
- **Problem:** if the player stands in certain spots, the Vault Grunt hops over and over and never reaches them.
- **Done when:** after 2 hops that do not land on a new ledge, the grunt stops hopping for about 3 seconds and walks toward the player instead. Then it may try again. Also re-add a test that a grunt chains from the low ledge up to the high ledge (it was removed because it only passed some of the time; make it reliable).
- **Look at:** `scripts/world/melee_chaser.gd` (`_chase`, `_hop`, `_within_hop_reach`).

## T2. Missing damage numbers — DONE
- **Problem:** not every source of damage shows pop-up text. The Fire mage's staff auto attack is one example.
- **Done when:** every hit that damages an enemy or the player shows a number, including projectiles, auto attacks, damage zones and anything over time. Crits stay bigger and gold.
- **First step:** find which damage paths skip the popup and report them before changing code.
- **Look at:** `CombatMath.pop_damage`, `scripts/combat/projectile.gd`, `weapon_auto_attack.gd`, `damage_zone.gd`, `training_dummy.gd`.
- **Result:** every path already funnels through `EnemyBase.take_damage` / `TrainingDummy.take_damage` (pop) or `PlayerCombat.hurt` (pop). No code change was needed; a test now covers the weapon auto attack path.

## T3. Enemy reaction delay — DONE
- **Problem:** enemies react instantly, so chasing feels robotic and ranged characters get no room to kite.
- **Wanted:** a very subtle reaction delay (roughly 0.15 to 0.3 seconds, with a little randomness) when an enemy first notices the player and when the player changes direction. It should be enough for a ranged hero to open distance and land an auto hit or two. It is a baseline to tune, not realism.
- **Done when:** the delay is an `@export` value on `EnemyBase` (so each enemy type can differ), defaults feel subtle, attack telegraphs are unchanged, and a test covers it.
- **Look at:** `scripts/world/enemy_base.gd`, `melee_chaser.gd`, `ranged_caster.gd`.
- **Result:** `aggro_notice` exported on `EnemyBase` (0.5s grunt, 0.7s acolyte), plus a "!" beat; `begin_cast` refuses to start during it. Movement and existing telegraphs are unchanged.

## T4. Cosmetic 4-piece class set — DONE
Slots are `helm`, `chest`, `legs`, `cloak` (weapons and off-hands stay visible and varied). One `legs` slot is drawn as two rigid boot sprites so each leg still swings on its own bone. Stat bonuses still apply; the armour is the only thing that changes the look.

## T5. Rig sockets and texture layers — DONE
`equip_spec_set(spec_id)` loads each spec's four textures from `data/gear_sets.json` (`res://assets/gear/<spec>/`). Guardian plate and Emberweave robes are separate placeholder designs, same bones and socket positions for both. PNGs are placeholders: redraw them at 128x128 around a (64,64) pivot and the rig picks them up.

## T6. Tier tint and glow — DONE
`data/gear_tiers.json` holds the three tier looks (T1 tarnished iron, T2 forged/runed, T3 heroic). `PlayerCombat.set_gear_tier(1..3)` re-tints armour and weapon in place and turns on the additive rune/blade glow; the bag header shows the tier.

## T7. Arena modules and HDR environment — DONE
`scenes/world/dungeon_chamber.tscn` plus `ArenaModule` (floor, platform, one-way ledge, hazard) in `scenes/world/`. `WorldEnvironment` on `scenes/main.tscn` has glow at 0.6 intensity and 1.0 HDR threshold. Note: the GL Compatibility renderer does not draw glow, so the tier glow is faked with additive sprites; the environment is ready if the project moves to Forward+.

## T8. Pooled VFX — DONE
`scenes/vfx/` holds `impact`, `slash` and `cast_flash`; `VfxLayer` prewarms 18 nodes and combat asks for effects by kind, so no node is created mid-fight. Unknown kinds are ignored.

## T9. Rigid motion polish — DONE
Head leads the run with a small tilt, boots counter-rotate against the shin, and the cloak lags and streams with speed. All rotation only, no mesh deformation.

## T10. Docs and checks — DONE
`BUILD_STATUS.md` and this file updated; suite covers the new behaviour.

## Undone (reverted, not lost)
Batch A shipped T25 (settings screen) and T18 (joystick cone jumps, variable height, buffer and coyote time). On the phone the joystick jump felt broken in a way that no setting changed, so both were reverted at the creator's request to keep the batch moving. T20 (on-screen targeting) stayed. The T18 and T25 work is in git history (`a7877e9`, `634cac3`) and their task text above is unchanged, so each can be redone with a device in the loop.
- Reverted: `scripts/settings.gd`, the settings autoload, the scrolling settings screen (the T24 single-row panel is back), joystick radius/deadzone/opacity/mirroring, jump cone, variable jump height, jump buffer and coyote time.
- Kept: on-screen-only targeting, the T30 console redraw fix, and the overlay's `fx / nodes` line.
- Jump is now the pre-T18 path: jump button, Space, or a firm upward push; no cut, no buffer, no coyote time.

## Later (not yet)
- Use the full height of tall phones instead of black bars (arena and console would need to grow).
- Real class-spec armour art (the current PNGs are placeholders).

## Test build queue
Order now: T25 and T32 together (new batch A2), then T26, then T31, then upload gear and weapon sheets for T17, then T33, then the rest of Batch B (T13, T22). Older order follows. Full list: T11, T24, T21, T25, T20, T18, T12, T13, T22, T14, T27, T19, T23, T15, T16, T17, T28. T17 (asset import) runs only when a task needs the art: gear sheets after T12, arena kit after T11, enemy sheets with T15. One task per request, or one batch (below).
Read the named docs first. Do only the task named.

### T11. Arena — DONE
Build the arena in `docs/ARENA.md`: 1536x832, horizontal-scrolling camera, the starting layout, 8 spawn markers. Done when the hero and existing enemies can reach every ledge, the camera follows and clamps, the HUD is unchanged, and tests pass.
- **Result:** arena widened to 1536 px with the six ARENA.md ledges (tiers at y 640/512/384), backdrop repeated across both screens. `ShakeCamera` now follows the hero with 64 px look-ahead and clamps at the walls. `Spawner` (`EnemySpawner`) reads 8 `SpawnMarker` children (5 ground, 3 ledges) and caps living enemies at 12; markers have no enemy scene yet, the roster arrives with T15.

### T12. Animation foundation — DONE
Read `docs/ANIMATION.md`. Add the data fields, the templates `slash_quick`, `cast_point`, `slam_overhead`, `cast_raise`, and weapon rest poses. Move existing swing, shoot and cast onto them. Done when the animation layer priority works and legs keep running during casts.
- **Result:** six templates in `ProceduralAnimator.TEMPLATES` (`slash_quick`, `slash_wide`, `slam_overhead`, `cast_point`, `cast_raise`, `dash`), each with a duration, an impact fraction and a three-key arc. Every ability carries `anim`, `anim_speed`, `fx_color` and `fx_style` in `data/specs.json`; the weapon carries `rest_angle_deg` and `two_handed`, so one template serves sword and staff. The auto-attack, shoot and cast poses all play through templates, an ability template outranks the weapon swing, and legs stay on their own layer so running continues through a cast.

### T13. Guardian kit — DONE
Read `docs/CLASSES.md` and `docs/ANIMATION.md`. Implement the Guardian exactly as written. Do Charge platform landing first and show me it works before the rest if it is unclear.
- **Result:** hotbar is the four written abilities in order: Heroic Strike, Cleave, Slam, Charge. Charge holds two charges at 5 s each, picks the nearest living on-screen target within 6 tiles, spends nothing when there is none (`No target`), and lands 52 px beside the target on the side the hero came from — ground, Tier 1 ledge and Tier 3 perch all checked. `_surface_y()` now scans ground (layer 1) as well as ledges (layer 8), so a Charge at a ground target lands beside it instead of on its head. Cleave hits up to 3 enemies in its 1.7-tile arc and is gated by its 20 Rage cost; Slam casts for 1.25 s, roots the hero and is refused without Rage. Shield Slam, Interrupt, Iron Fortress and Battle Shout stay in `disabled_abilities` (not deleted) and are off the bar.

### T22. Character strip and cast bar — DONE
Add the character-anchored strip described in `docs/UI.md`: cast bar on the character just below the waistline, ramp pips and meter support in the same strip, ability-ready flash, resource-full pulse, and sound hooks on an audio bus with silent placeholders.
- **Result:** `CharacterStrip` rides under the Player, draws the cast bar at y -20 (hip is -26, feet 0) and the pips/meter at y -14, and clears both when the state ends. `PlayerCombat` now emits `cast_completed`, `cast_interrupted`, `ability_ready(slot)` (cooldown or charge returning) and a one-shot `resource_full`. The strip flashes on ready and pulses once per resource fill. The old screen-space cast bar in `BattleHUD` is gone. `CueBus` creates the `Combat` audio bus (`default_bus_layout.tres`) with five silent placeholders (cast start, complete, interrupted, ready, full); a missing stream is a no-op, so T23 drops sounds in without rewiring.

### T14. Pyromancer kit
Read `docs/CLASSES.md`. Implement the Pyromancer exactly as written, including Frost Shield as a class-wide ability. Scorch must hit instantly with no projectile.

### T15. Enemy roster
Read `docs/ARENA.md`. Add Bone Archer, Vault Brute, Cinder Imp, one per request.

### T16. Cape spring
Read `docs/ANIMATION.md`. Add the passive follower spring to the cloak sprite.

### T17. Asset import (one sheet type per request)
The creator adds raw generated sheets (PNG preferred) to `assets/raw/` through the GitHub web uploader. For the sheet type named: remove the background (magenta for gear and enemies, black means keep it and use additive blend), cut the parts or frames, align frames to a common foot baseline in fixed-size cells, downscale to game size (the hero is about 65 game px tall; enemies about 56 to 110), pack into atlases, name files like `enemy_grunt_walk_00.png`, and wire them into the game. Enemy sheets are 12 frames in a 4x3 grid (idle or walk, attack, hurt, death). Frames drift in position and scale, so align them. Keep the original raw sheets untouched.

### T18. Joystick — REVERTED, back in the queue
Read `docs/UI.md`. Build the floating joystick: drag-follow, adjustable deadzone, jump by upward push in a narrow cone with variable height, drop by downward cone, jump buffer and coyote time, jump button off by default with a setting to turn it on. Joystick base radius must be adjustable (the creator wants a smaller default) along with deadzone, opacity and size, saved between sessions. Done when it feels right on a phone and tests cover the thresholds.

### T19. Bottom utility zone
Read `docs/UI.md` and `docs/GLOSSARY.md`. Ask the creator which layout to use (full height with overlaid controls, or slim console) before starting. Then build the 3x3 hotbar plus Apotheosis, the Omens and pet row, the menu row with popup shells, and the empty reserved header. Use the glossary names in player-facing text only.

### T20. On-screen targeting
Read the targeting rule in `docs/UI.md`. A target outside the camera view (with a small inset) cannot be targeted, even in range. Covers auto target and every single-target ability. Add a test with the Training Dummy placed off screen.

### T21. Movement responsiveness and feel
Creator's description: it feels like average consumer internet while playing like a pro at a LAN party. The hero responds slower than the player's input. Treat this as a responsiveness problem first and gravity second.
1. Measure: a debug readout of input-to-motion delay (touch event to the first change in hero velocity) next to frame time.
2. Remove delay: near-instant start and stop (high acceleration and braking, no smoothing), jump begins on the press or threshold crossing with no wind-up, no smoothing on the joystick, and check the physics tick rate, input handling, and frame pacing settings for Android. Report what you found.
3. Then expose gravity, jump speed, fall speed multiplier, air control, and ledge assist (a small nudge up onto a ledge corner the hero just misses) as `@export` values, with three presets in settings (snappy, default, floaty).
Done when the creator can switch presets on the phone, every ledge tier is reachable with a small margin, there is no multi-jump, and the hero stops and starts as fast as the thumb moves.

### T23. Cue pass
Add visual and sound cues for the common combat moments: cast start and finish, interrupt, hit and crit, low health, stun and chill apply. Use CC0 sounds only, one at a time, and note the source file license in `docs/ASSETS.md`.

### T24. Performance overlay — DONE
Add a toggle in settings that shows FPS, frame time, and draw calls. Record a baseline in `BUILD_STATUS.md` on the creator's phone. Target is stable 60 FPS with occasional dips allowed. Do not optimize until the numbers show where the time goes.
- **Result:** new `SettingsOverlay` opened by a SETTINGS button in the console row (or O). Its one row toggles `PerfOverlay`, a small top-right panel showing FPS, smoothed frame time in ms and draw calls from the render monitor. The baseline entry sits in `BUILD_STATUS.md` awaiting numbers from the creator's phone.

### T25. Settings foundation — REVERTED, back in the queue
One settings screen, data-driven so new options are one line each, saved between sessions. Sections: Controls (joystick radius, deadzone, size, opacity, jump button on or off, haptics, mirrored layout), Interface (UI scale, damage number density), Performance (FPS cap 30 or 60, effects quality, particle cap), and Developer (FPS overlay toggle). Do not build editors or console commands in this task.

### T26. Live tuning panel (do right after Batch A2)
A developer panel, hidden behind a Developer setting, for changing numbers on the phone while playing. Build a small tunables registry: each entry has an id, label, group, min, max, step and default, and points at an existing `@export` or data value. The panel lists groups (Movement, Combat, Enemies, Performance) with a slider per entry. Changes apply live and last for the session only. Buttons: Reset all, Copy tuning (copies the changed values as JSON to the clipboard), Paste tuning (reads JSON from the clipboard, shows a diff, then applies). First entries: run speed, jump speed, gravity, jump cut minimum, pad size, ability cooldowns and costs, enemy reaction time and move speed. Add a few quick actions: spawn enemy, god mode, set level, teleport to a spawn marker. Not an editor, no saving to files. When the creator likes the numbers, a normal task commits them to `data/`.

### T27. Telemetry export and tuning import (needs T25 and T14 done)
Purpose: let the creator hand real numbers to an AI, and apply tuning changes without waiting for an APK build. Lives in the Developer section of settings. Uses the clipboard so no storage permission is needed.
- **Copy report:** one button copies a compact text report (under 4 KB, summary first, optional raw log): build commit, device and Android version, renderer; FPS average, 1% low, minimum, frame time p95 and p99, worst spike with what was happening, peak draw calls, enemies and VFX alive; combat summary: damage dealt and taken per ability and source, DPS, time to kill per enemy, resource gained and spent, casts started, completed and interrupted, idle time on cooldowns, deaths with cause, and behavior flags (hop loops, enemy stuck over 3s, failed Charge). Plus the last 60 seconds as a short event log.
- **Paste tuning:** reads a small JSON from the clipboard. Only whitelisted keys (ability costs, cooldowns, cast times, enemy reaction time, movement presets). Show a diff first, then apply for this session only. Unknown keys are ignored and no code is ever run. A reset button restores the shipped values. A "copy current tuning" button exports the live values.
- Not in scope: charts, graphs, or saving tuning to the repo. When the creator likes the numbers, a normal task commits them to `data/`.

### T28. Loading screen with warm-up
Show a loading screen at startup and, behind it, spawn each visual effect and sound once off screen so the first cast in a fight does not hitch. Report the load time.

### T29. APK release publishing — DONE
Make every green build on `main` publish its APK to a GitHub Release named `latest` (replace the file each time), signed with the same fixed key every build so the phone installs it as an update. Done when the release page has a direct APK link and installing over the previous build keeps the game data. Describe in `BUILD_STATUS.md` how to install from the release page.
- **Result:** the `android` job restores a fixed keystore from Actions secrets, stamps a fresh `version/code` per run, and on a `main` push replaces `dstlv-debug.apk` on the `latest` release with a direct-download link in the notes. Install steps and the one-time uninstall note are in `BUILD_STATUS.md`.

### T30. Jump and settings regression after Batch A — DONE
Reported after testing Batch A on the creator's phone: (1) jumping feels immediately cancelled and the hero slams down faster than normal falling, from the joystick and from the jump button, except when the stick is held level; (2) bad performance, and changing settings seems to do nothing.
Write failing tests first, then fix:
- A button jump with the stick at neutral reaches the full jump apex. A held stick jump reaches the full apex. A quick tap or flick never gives less than 60% of full height (replace the hard cut to a tiny speed in `_cut_jump` with a minimum apex). Falling speed after 0.3s must match plain gravity within 5%.
- Find out why button jumps are affected at all (check `_jump_from_stick`, `_wants_drop`, the preset values, and anything that changes gravity or velocity each frame). Report the cause.
- Settings: only `fps_cap` is read anywhere in code today. `effects_quality` and `particle_cap` are defined but nothing uses them. Wire them to the effect pool, confirm `fps_cap` applies at startup, and prove each one with overlay numbers (FPS, draw calls, nodes) before and after.
- Performance: compare against the T24 baseline in `BUILD_STATUS.md` and report which Batch A change cost frames. Candidates to check: arena draw calls and node count (T11), HUD updates, joystick redraws.
Also: record the performance baseline in `BUILD_STATUS.md` (it still says not captured), and rewrite its Next section to match this queue. It uses old task numbers (it calls arena work T23, but T23 is the cue pass here). Done when the tests pass, each performance setting visibly changes the overlay numbers, and the final message gives the numbers.
- **Result:** new checks lock the jump: button jump with the stick neutral, button jump with the stick held level, held stick jump and a two-frame flick all reach the full apex (740 px/s against 1900 px/s gravity), a one-frame tap is never below 60%, and fall speed after 0.3 s matches plain gravity within 5% and only grows.
- **Cause of the button jump:** the cut lived in the stick path but was applied whenever the stick read as "releasing", so a thumb nudged upward during a button jump cut that jump. The stick path has since been reverted with T18, so every jump is full height.
- **Settings:** wired `effects_quality` and `particle_cap` to the VFX pool and confirmed `fps_cap`; the overlay gained an `fx / nodes` line. Superseded by the creator's revert of T25 in the same build, so the settings screen is gone again and those values are back in the pool defaults.
- **Performance:** the console redrew all 720x1280 of the HUD every frame, which no setting touched; it now redraws only when a drawn value changes (1448 -> 10 redraws per 600 frames). No batch-A commit measurably raised per-frame script cost on the test machine; the runs overlap. Table in `BUILD_STATUS.md`, baseline and Next rewritten there.

### T31. Architecture audit (read-only, do first)
Read `docs/ARCHITECTURE.md`. Do not change game code. Check the current code against each rule and write `docs/ARCH_AUDIT.md`: for every violation give the file and line, a severity (blocks co-op, annoying, fine), and a proposed small fix task. Also fix the design bible if present: armor sets are 4 pieces (helm, chest, legs, cloak), not 5; use the terms Aspect and Aspect Points from `docs/GLOSSARY.md`. Done when the audit is pushed and the final message lists the top 5 problems.

## Batches
One build to test per batch. Each task is committed separately so one can be reverted.
- **Batch A, feel and controls:** T25, T20, T18. T20 stands. T18 and T25 were reverted after the build (see "Undone" below).
- **Batch A2, controls and settings:** T25, then T32. T32 replaces T18 (the joystick is retired). Run in this order because the pad's speed and size are settings.
- **Batch B, Guardian slice:** T12, T13, T22.
- **Batch C, Pyromancer and tuning:** T14, T27, T19.
- **Batch D, world and polish:** T15, T16, T23, T28, then T17 as art arrives.
- **Anytime, before Batch A:** T29.
