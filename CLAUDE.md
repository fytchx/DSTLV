# CLAUDE.md: how to work on DSTLV

DSTLV (Dreadspire: The Ley-Vaults) is a portrait 720x1280 side-scrolling ARPG for Android, built in Godot 4.3 (GDScript, GL Compatibility). Game design lives in `docs/DESIGN.md`. Read it only when a request touches design. Current state is in `BUILD_STATUS.md`. Queued work is in `docs/TASKS.md`.

## Who you work with
The creator is a designer, not a programmer. They cannot run the game until your change is pushed to GitHub and the new APK is built. A wasted build cycle costs them real time. Plain English only, short replies.

## Scope rule
Do only the task named. If you see other work worth doing, add it to `docs/TASKS.md` as a proposal and stop. Never invent tasks, features or slots, and never start a new task in the same push.

## Long-term vision docs
`docs/DESIGN_BIBLE.md` (if present) and `docs/DESIGN.md` describe the long-term game. They are not task lists. Never implement from them unless a task names a section. The test build scope is only what `docs/CLASSES.md` and `docs/TASKS.md` say.

## Architecture
Read `docs/ARCHITECTURE.md` before any task that touches combat, data, saves, input or randomness. If a task would break a rule, stop and say so.

## Batches
When asked for a batch (see Batches in `docs/TASKS.md`), do its tasks in the listed order. Commit each task separately with its T number, run the full tests after each one and fix failures before moving on, then push once at the end. Send one final message covering all tasks: what changed, a short test checklist per task, and the APK location. If a task is blocked, stop there, push what is finished, and say so. The scope rule still applies inside a batch: no extra tasks.

## What to do on every request
1. **Acknowledge** in one or two sentences: what you understood they want.
2. **Check the rules**: read this file, `BUILD_STATUS.md`, and the matching entry in `docs/TASKS.md` if the request names one (for example "do T2").
3. **Decide**: if the request is clear and doable, start. If something is unclear, or it conflicts with `docs/DESIGN.md`, ask at most 3 short plain-English questions and wait. Never invent mechanics, and do not ask permission for obvious things.
4. **Work small**: one change at a time. No unrelated refactors. Never delete or rename files unless asked. Keep stats and tuning numbers in data files or `@export` variables, not buried in logic.
5. **Verify before pushing** (from the repo root, both must pass):
   - `godot --headless --path . --import`
   - `godot --headless --path . res://tests/run_tests.tscn`
   Add or update a test for any behavior you change. If a test is flaky, say so instead of deleting it.
6. **Push to `main`** unless the creator asks for a branch.
7. **Wait for the build.** Watch the `Build` workflow in GitHub Actions. If it fails, fix it and push again without asking. Do not tell the creator it is done until the `android` job is green.
8. **Update `BUILD_STATUS.md`** (keep it short) and tick the task in `docs/TASKS.md`.

## Your final message (use this shape)
- **Changed:** up to 3 lines, plain English.
- **Test it:** exact steps to see the change in the game.
- **APK:** GitHub, Actions tab, latest `Build` run, artifact `dstlv-debug-apk`. Say the run is finished and green.
- **Not verified:** anything you could not check (real-device feel, frame rate).

## Code conventions
- Stats are integers. Percentages are integer form, applied with `floori()`.
- Enemy and player gravity must stay equal (a test enforces it).
- Use `@export` variables or `data/` files for anything the creator may want to tune.
- Placeholder shapes first. No final art until the mechanic feels right.
- Keep replies and commit messages short. Do not paste whole files back into chat.
