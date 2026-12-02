# UI

## Screen zones (top to bottom)
1. **Header (reserved):** about 96 game px, empty placeholder for now. Later: Brand (class and spec badge with level), character frame (name, title, Covenant underneath), settings, server time, location and Depth, and The Eye (map and menu hub). Reserve the space now so the camera and arena math never change later.
2. **Arena view:** the combat view. Kept fairly close on purpose.
3. **Bottom utility zone:** joystick, hotbar, resource rows, menu row.

The creator is still choosing between "full height with overlaid controls" and "slim console". The layout task must ask which before starting.

## Joystick (left)
- Floating: appears wherever the thumb lands, no fixed spot. Drag-follow: if the thumb passes the base edge, the base moves with it.
- Adjustable movement deadzone (start 12%, exposed in settings).
- **In the current build (after the T18 revert):** movement only. Jump is the JUMP button, Space, or a firm upward push of the stick; every jump is full height, with no cut, buffer or coyote time. The stick does not drop the hero through ledges yet.
- **Planned for T18 (not in the build):** jump by upward push in a narrow cone so diagonal running does not hop, variable height by easing the stick back, downward cone to drop through ledges, jump buffer and coyote time about 0.1s each, a haptic tick at the threshold, a small default base radius, and adjustable radius, deadzone, opacity and size saved between sessions. Mirrored layout option too. Evaluated on the phone before it stays.
- Combat-info panels that only display (no tapping) can sit under the joystick area.

## Hotbar (right)
- 3x3 grid plus one larger Apotheosis button set slightly apart. The most used abilities go near the thumb's resting corner.
- Above the grid: pet hotbars (tappable) only.

## Menu row (bottom)
Litany, Altar (Boons), Crafts, Reliquary, and later others. Each opens a popup over the main screen, in the middle band, leaving the bottom row tappable. In the test build, popups pause combat (tunable).

## Settings (test build)
- Opened by the SETTINGS button at the right of the console row, or the O key.
- One row for now: the performance overlay toggle.
- The overlay sits top-right under the weapon readout and shows FPS, smoothed frame time in ms, draw calls, and `N fx / M nodes` (effects playing now and total scene nodes). It is off by default and never blocks touches.
- The console redraws only when a value it draws changes (health, resource, cast bar, weapon line, buffs), not every frame.

## Character-anchored strip (over the hero)
- Cast bars sit on the character, just below the waistline, not at the top of the screen. Small, semi-transparent, readable at hero size, never covering the feet.
- Omens pips, Heating Up style ramp meters, and any other class ramp-up show in the same strip, under the cast bar. The test kit has none yet, but build the strip so a spec can add pips or a meter.
- Every state has cues: cast start, cast complete, interrupted, ability ready flash, resource full pulse. Sound hooks exist from the start (silent placeholders are fine).

## Targeting rule
A target must be visible on screen to be targeted, even if it is inside range. Use the camera view with a small inset so it is clearly visible. Applies to auto target, tap targeting, Charge and every single-target ability. Area effects still hit by area.

## Combat text
- Every hit and every DoT tick shows its own number.
- Stuns and chills play a short animation, then leave a subtle lasting effect on the character.
- Later: rules for stacking and fading when many ticks overlap.
