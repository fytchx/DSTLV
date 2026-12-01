# BUILD_STATUS

## State
Milestones 1 to 3 done: portrait HUD with floating joystick and 1x2x3 staircase hotbar, Skeleton2D rig with procedural animation, Guardian and Fire specs, weapon auto attacks, combat juice (hit stop, shake, damage numbers), two enemy types (Vault Grunt, Ley-Acolyte), training dummy, loot, inventory and bag screen. Enemies can climb and drop through ledges.

## Run and test
- Import: `godot --headless --path . --import`
- Tests: `godot --headless --path . res://tests/run_tests.tscn` (108 checks, all passing at last run)
- APK: GitHub, Actions tab, latest `Build` run, artifact `dstlv-debug-apk`.

## Known issues
See `docs/TASKS.md` (T1 to T3 are open).

## Not verified on a device
Frame rate and touch feel have only been checked by the creator by hand.

## Next
After T1 to T3: Chamber 1 scripted gatekeeper instance (see `docs/DESIGN.md` section 7), then gear sprites on the rig sockets.
