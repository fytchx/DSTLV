# UI

## Screen zones (top to bottom)
1. **Header (reserved):** about 96 game px, empty placeholder for now. Later: Brand (class and spec badge with level), character frame (name, title, Covenant underneath), settings, server time, location and Depth, and The Eye (map and menu hub). Reserve the space now so the camera and arena math never change later.
2. **Arena view:** the combat view. Kept fairly close on purpose.
3. **Bottom utility zone:** joystick, hotbar, resource rows, menu row.

The creator is still choosing between "full height with overlaid controls" and "slim console". The layout task must ask which before starting.

## Joystick (left)
- Floating: appears wherever the thumb lands, no fixed spot. Drag-follow: if the thumb passes the base edge, the base moves with it.
- Adjustable movement deadzone (start 12%, exposed in settings).
- Jump button is OFF by default. Jump is a firm upward push inside a narrow cone, so diagonal running does not hop. Easing the stick back below the threshold cuts the jump short (variable height). Downward cone drops through ledges.
- Jump buffer and coyote time, about 0.1s each. Light haptic tick when crossing the jump or drop threshold. Track each thumb separately.
- Optional jump button in settings for new players. Mirrored layout option.
- Combat-info panels that only display (no tapping) can sit under the joystick area.

## Hotbar (right)
- 3x3 grid plus one larger Apotheosis button set slightly apart. The most used abilities go near the thumb's resting corner.
- Above the grid: pet hotbars (tappable) only.

## Menu row (bottom)
Litany, Altar (Boons), Crafts, Reliquary, and later others. Each opens a popup over the main screen, in the middle band, leaving the bottom row tappable. In the test build, popups pause combat (tunable).

## Settings (test build)
- Opened by the SETTINGS button at the right of the console row, or the O key.
- One scrollable list built from `Settings.OPTIONS`; a new option is one line in `scripts/settings.gd` (label, type, range/choices, default). Values save to `user://settings.cfg`.
- Sections: Controls (joystick radius, deadzone, size, opacity, jump button, haptics, mirrored layout), Interface (UI scale, damage number density), Performance (FPS cap, effects quality, particle cap), Developer (performance overlay).
- The overlay sits top-right under the weapon readout and shows FPS, smoothed frame time in ms, draw calls, and a third line `N fx / M nodes` (effects playing, total scene nodes). It is off by default and never blocks touches.
- Effects quality: Low draws hit sparks only; Normal and High draw sparks, swing arcs and cast flashes. Particle cap (32/64/128) sets how many effect nodes the pool holds and how many may play at once, so the overlay's node count follows it.
- The console redraws only when a value it draws changes, not every frame.
- Mirrored layout moves the joystick to the right and the hotbar/jump button to the left.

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
