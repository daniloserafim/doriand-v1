# MVP Integration

## Run

Editor flow:

1. Open `project.godot` in Godot 4.x.
2. Run `res://scenes/main.tscn`.
3. Start a new match from the menu and play through the hotseat shell.

CLI flow when a Godot binary is available on `PATH`:

```bash
godot4 --path . --scene res://scenes/main.tscn
godot4 --headless --path . --script res://scripts/debug/content_validation_runner.gd
godot4 --headless --path . --script res://scripts/debug/mvp_smoke_test_runner.gd
```

If your installation uses `godot` instead of `godot4`, replace the executable name.

## Complete In V1

- seeded match creation and content boot validation
- full setup flow for 2 local hotseat players
- stage start and restart with reversed turn order
- turn roll resolution, production, totem/storm movement, chaos handling, standard draw, and mandatory hand-card use
- simultaneous reverse draft passing at round wrap
- structure builds, fortress upgrades, expeditions, bridge permissions, and guard-post toll storage/collection
- exploratory campaigns into ruins, PVP conquest campaigns, sentinel fights, combat betting, structure attacks, and takeover resolution
- relic-count victory and final VP scoring
- banner tracking for `Paladin`, `Unifier`, `Expansionist`, `Glorious Soldier`, and `Merciless`
- deterministic smoke coverage for setup, a normal turn, expedition permissions/tolls, PVP takeover, ruin plus sentinel resolution, stage transition, and endgame scoring

## Assumptions Made

- banner VP values are authored in content as conservative placeholder `3 VP` each
- relic VP values are authored in content as conservative placeholder `3 VP` each until authored values replace them
- `Expansionist`, `Unifier`, and `Glorious Soldier` are unique live awards; ties leave the banner unassigned instead of breaking arbitrarily
- `Merciless` and `Paladin` are persistent achievements once earned
- exploratory campaigns are the ruin-only public entry point into sentinel combat; conquest still supports ruin targets in the canonical rules layer for deterministic/system use
- `Glorious Soldier` only tracks living, non-collapsed creatures still in live zones

## V2-Ready Extension Points

- content-driven VP values already live in JSON definitions for relics and banners
- the canonical validator/resolver surface still exposes non-V1 actions such as negotiation, optional discard, impulse buying, and broader card activation
- combat participant state, betting tables, tie resolution, and persistent creature records are separated cleanly enough for authored stats/equipment later
- board routing, siege detection, and takeover helpers are independent of the UI shell and can support richer presentation or AI later

## Intentionally Out Of Scope For V1

- AI, networking, persistence, save/load, and replay tooling
- authored animation, polish, audio, and accessibility passes
- non-canonical card action authoring outside the mandatory-use shell
- broader banner/content set beyond the tracked MVP banners
- final balance, final relic VP tuning, and full authored combat stat blocks
