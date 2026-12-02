# BUILD_STATUS

## State
Milestones 1 to 3 done: portrait HUD with floating joystick and 1x2x3 staircase hotbar, Skeleton2D rig with procedural animation, Guardian and Fire specs, weapon auto attacks, combat juice (hit stop, shake, damage numbers), two enemy types (Vault Grunt, Ley-Acolyte), training dummy, loot, inventory and bag screen. Enemies can climb and drop through ledges. The grunt stops hopping for 3 seconds after two hops that gain no height (T1).

T2-T24 added: enemies pause on first sight (`aggro_notice`), gear is a cosmetic 4-piece class set (helm, chest, legs, cloak) with per-spec art in `data/gear_sets.json`, three tier looks in `data/gear_tiers.json` with glow, a modular arena kit and HDR WorldEnvironment, pooled impact/slash/cast VFX, and extra rigid motion (head lead, boot counter-swing, cloak drag). T11: the arena is a 1536 px scrolling room with the six ARENA.md ledges, a follow camera that clamps at the walls, and 8 spawn markers with a 12-enemy living cap. T24: settings panel (SETTINGS button or O) with a performance overlay showing FPS, frame time and draw calls.

## Run and test
- Import: `godot --headless --path . --import`
- Tests: `godot --headless --path . res://tests/run_tests.tscn` (166 checks, all passing at last run)
- APK: GitHub, Actions tab, latest `Build` run, artifact `dstlv-debug-apk`.

## Known issues
The GL Compatibility renderer does not draw WorldEnvironment glow; tier glow is faked with additive sprites. Armour art is placeholder. See `docs/TASKS.md` "Later (not yet)".

## Not verified on a device
Frame rate and touch feel have only been checked by the creator by hand. Armour alignment and bloom have not been seen on a phone.

## Performance baseline (T24)
Not captured yet. On the phone: SETTINGS → PERFORMANCE OVERLAY: ON, fight one wave, then report the three steady numbers. Target is a stable 60 FPS; do not optimise before these are known.

## Next
T21 (responsiveness, next in the test build queue), then T20. Then T18 and T12. Chamber 1 gatekeeper and real class-spec armour art stay on the Later list.
