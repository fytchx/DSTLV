# BUILD_STATUS

## State
Milestones 1 to 3 done: portrait HUD with floating joystick and 1x2x3 staircase hotbar, Skeleton2D rig with procedural animation, Guardian and Fire specs, weapon auto attacks, combat juice (hit stop, shake, damage numbers), two enemy types (Vault Grunt, Ley-Acolyte), training dummy, loot, inventory and bag screen. Enemies can climb and drop through ledges. The grunt stops hopping for 3 seconds after two hops that gain no height (T1).

T2-T29 added: enemies pause on first sight (`aggro_notice`), gear is a cosmetic 4-piece class set (helm, chest, legs, cloak) with per-spec art in `data/gear_sets.json`, three tier looks in `data/gear_tiers.json` with glow, a modular arena kit and HDR WorldEnvironment, pooled impact/slash/cast VFX, and extra rigid motion (head lead, boot counter-swing, cloak drag). T11: the arena is a 1536 px scrolling room with the six ARENA.md ledges, a follow camera that clamps at the walls, and 8 spawn markers with a 12-enemy living cap. T24: settings panel (SETTINGS button or O) with a performance overlay showing FPS, frame time and draw calls. T29: every green `main` build publishes its APK to the GitHub Release `latest`, signed with one fixed key and a new version code each run. Batch A: a data-driven settings screen saved between sessions (T25), single-target picks that only see on-screen enemies (T20), and the floating joystick with cone jumps, variable height, buffer, coyote time and live tuning (T18).

## Run and test
- Import: `godot --headless --path . --import`
- Tests: `godot --headless --path . res://tests/run_tests.tscn` (195 checks, all passing at last run)
- APK: GitHub, Actions tab, latest `Build` run, artifact `dstlv-debug-apk`.

## Install on your phone (T29)
1. Open https://github.com/fytchx/DSTLV/releases/latest on the phone.
2. Under Assets tap `dstlv-debug.apk`. The direct link is https://github.com/fytchx/DSTLV/releases/download/latest/dstlv-debug.apk.
3. Allow "Install unknown apps" for your browser when Android asks.
4. Tap Install. Later builds install straight over the old one and keep your data.
- One-time step: the first build from this release has a new signing key, so uninstall the old DSTLV once. After that every build updates over the top.
- The signing key lives only in the repo's Actions secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASS`). Do not delete them, or future builds cannot update an installed app.

## Known issues
The GL Compatibility renderer does not draw WorldEnvironment glow; tier glow is faked with additive sprites. Armour art is placeholder. See `docs/TASKS.md` "Later (not yet)".

## Not verified on a device
Frame rate and touch feel have only been checked by the creator by hand. Armour alignment and bloom have not been seen on a phone.

## Performance baseline (T24)
Not captured yet. On the phone: SETTINGS → PERFORMANCE OVERLAY: ON, fight one wave, then report the three steady numbers. Target is a stable 60 FPS; do not optimise before these are known.

## Next
T21 (responsiveness) and T23 (arena verticality and kit), then Batch B: T12, T13, T22. Chamber 1 gatekeeper and real class-spec armour art stay on the Later list.
