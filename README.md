# DSTLV — Dreadspire: The Ley-Vaults

A pocket-MMO side-scrolling ARPG for Android, built in Godot 4.3.
Portrait 720x1280, left thumb moves, right thumb runs six active abilities on a
`1x2x3` staircase.

AI workflow rules: [CLAUDE.md](CLAUDE.md). Game design: [docs/DESIGN.md](docs/DESIGN.md).
Current build state: [BUILD_STATUS.md](BUILD_STATUS.md). Open work: [docs/TASKS.md](docs/TASKS.md).

## Run it

1. Install Godot 4.3+ (standard build).
2. Open `project.godot` and press Play. It boots the greybox HUD test scene:
   drag anywhere in the lower-left to move, tap JUMP, tap the staircase slots.
3. Desktop keyboard fallback: A/D or arrows, Space to jump.

## Layout

```
scenes/      main.tscn + ui/ components
scripts/     ui/, player/, world/
data/        GDD-derived specs, items and spells as typed Resources
assets/      imported sprites, icons, audio
docs/        design notes and ADRs
.github/     Android APK workflow
```

## Conventions

- Gameplay logic in GDScript; heavy data in `data/` as `Resource` classes, not
  hardcoded constants.
- All stats are integers; percentages are integer form, applied with
  `floori()`.
- Modular scenes with clear boundaries — no monolithic scripts.
