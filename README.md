# Doriand V1

Playable Godot 4 MVP for a 2-player local hotseat, 2D, mouse-only, fixed-camera digital board game.

## Run

1. Open the project in Godot 4.x.
2. Run the main scene at `res://scenes/main.tscn`.
3. Start a new 2-player hotseat match from the main menu.
4. Drive setup, turn flow, routing, conquest, combat, and stage progression from the in-game action panel and board selections.

If you have a CLI build on `PATH`, the equivalent launch commands are:

```bash
godot4 --path . --scene res://scenes/main.tscn
godot4 --headless --path . --script res://scripts/debug/content_validation_runner.gd
godot4 --headless --path . --script res://scripts/debug/mvp_smoke_test_runner.gd
```

If your installation exposes the binary as `godot` instead of `godot4`, substitute that command name.

## MVP Coverage

The repository now supports a full V1 hotseat loop:

- match boot, content validation, seeded setup order, kingdom assignment, starting relic selection, camp and tower placement
- stage start, standard turn roll resolution, resource production, totem and storm movement, chaos resolution, standard draw, mandatory card use, and reverse-direction draft passing
- contextual board actions through the rules layer for structure building, upgrades, expeditions, ruin exploration, conquest campaigns, bridge permissions, and guard-post tolls
- PVP combat, sentinel combat, structure attack, takeover resolution, stage transition with reversed order, relic victory, and endgame VP counting
- banner tracking for `Paladin`, `Unifier`, `Expansionist`, `Glorious Soldier`, and `Merciless`

## Docs

- MVP integration notes: `docs/mvp_integration.md`
- rules assumptions: `docs/rules_assumptions.md`
- architecture notes: `docs/architecture.md`

## Validation

- Startup boot validates the V1 content manifest before creating a match.
- Content validation runner: `godot4 --headless --path . --script res://scripts/debug/content_validation_runner.gd`
- MVP smoke runner: `godot4 --headless --path . --script res://scripts/debug/mvp_smoke_test_runner.gd`
