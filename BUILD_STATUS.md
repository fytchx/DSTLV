# BUILD_STATUS

## State
Milestones 1 to 3 done: portrait HUD with floating joystick and 1x2x3 staircase hotbar, Skeleton2D rig with procedural animation, Guardian and Fire specs, weapon auto attacks, combat juice (hit stop, shake, damage numbers), two enemy types (Vault Grunt, Ley-Acolyte), training dummy, loot, inventory and bag screen. Enemies can climb and drop through ledges. The grunt stops hopping for 3 seconds after two hops that gain no height (T1).

T2-T29 added: enemies pause on first sight (`aggro_notice`), gear is a cosmetic 4-piece class set (helm, chest, legs, cloak) with per-spec art in `data/gear_sets.json`, three tier looks in `data/gear_tiers.json` with glow, a modular arena kit and HDR WorldEnvironment, pooled impact/slash/cast VFX, and extra rigid motion (head lead, boot counter-swing, cloak drag). T11: the arena is a 1536 px scrolling room with the six ARENA.md ledges, a follow camera that clamps at the walls, and 8 spawn markers with a 12-enemy living cap. T24: settings panel (SETTINGS button or O) with a performance overlay showing FPS, frame time and draw calls. T29: every green `main` build publishes its APK to the GitHub Release `latest`, signed with one fixed key and a new version code each run.

Batch B so far: T12 animation templates, T13 Guardian kit (Heroic Strike, Cleave, Slam, Charge with two charges that lands on any ledge height), T22 character strip (cast bar on the hero below the waistline, ramp pips and meter, ability-ready flash, resource-full pulse, and a Combat audio bus with five silent cue placeholders).

## Run and test
- Import: `godot --headless --path . --import`
- Tests: `godot --headless --path . res://tests/run_tests.tscn` (229 checks, all passing at last run)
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

## Performance baseline (T24 + T30)
Measured headless with `godot --headless --path <tree> res://tests/perf_bench.tscn` (600 frames, 12 enemies hit every 7th frame; the bench is not committed). `redraws` = console redraws in those 600 frames, median of the runs:

| Tree | Nodes | Redraws / 600f | Script ms/frame |
|---|---|---|---|
| T24 `2e4fddf` | 247 | 1448 | 16.1 / 17.2 / 21.3 |
| Batch A `634cac3` | 299 | 600 | 32.8 / 26.5 |
| Now (batch A reverted + redraw fix) | 248 | 10 | 15.4 / 19.2 / 20.7 |

The always-on console redraw cost about 2.4 redraws per frame from T24 on, and no setting touched it, which is why changing settings changed nothing. It now redraws only when a drawn value changes. Headless has no rasterizer, so the phone-side gain in FPS only shows on a device.
On the phone: SETTINGS → PERFORMANCE OVERLAY: ON, fight one wave, and report FPS, draw calls and `fx / nodes`. Target is a stable 60 FPS.

## Undone in this build
Batch A's T25 (settings screen) and T18 (joystick cone jumps, variable height, buffer, coyote time) are reverted at the creator's request: the joystick jump felt broken on the phone and no setting changed it. T20 (on-screen targeting) stays. Jump is the pre-T18 path: JUMP button, Space, or a firm upward push, always full height. The settings screen is back to the T24 one-row panel with the performance overlay toggle. The two tasks are back in `docs/TASKS.md` as not done. T30's jump checks stay in the suite (full apex from every jump source, tap and flick never below 60%, fall equals plain gravity), so a future joystick rework cannot quietly bring the stub jump back.

## Next
T14 (Pyromancer kit), then the rest of batch C. T21 (responsiveness) and the reverted T18/T25 stay queued for when the phone is in the loop. Chamber 1 gatekeeper and real class-spec armour art stay on the Later list.
