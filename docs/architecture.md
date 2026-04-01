# Architecture

## Goals

This foundation is built for a rules-first boardgame architecture where the UI is replaceable and the game state is deterministic under a seed.

## Separation of Rules and UI

- UI lives under `res://scripts/ui/`.
- App orchestration lives under `res://scripts/app/`.
- Rules, state, data loaders, board topology, and RNG abstractions live under `res://scripts/core/`.
- No autoload singletons are used in this foundation pass. The current scope does not need global mutable services, and avoiding them keeps future save/load, replay, and multiplayer boundaries cleaner.
- The UI never mutates game state directly. It creates a `GameAction` and sends it through `MatchController.apply_action()`.
- `CanonicalRulesEngine.apply_action()` always runs validation before resolution.

Flow:

1. UI creates `GameAction`.
2. `CanonicalActionValidator` returns either `null` or a `ValidationFailure`.
3. `CanonicalActionResolver` applies a canonical state mutation.
4. A `StateMutationResult` is returned with a structured mutation list and `ActionLogEntry`.

## State Model

Core state classes are in `res://scripts/core/state/`.

- `MatchState` is the root aggregate.
- `GameConfig` is loaded from JSON.
- `StageState`, `RoundState`, and `TurnState` model match progression.
- `BoardState` contains `TileState`, `VertexState`, and `EdgeState`.
- `PlayerState` contains `DeckState`, `CombatState`, `ResourceState`, `RelicState`, and `BannerState`.
- `BuildingState`, `FortressState`, and `RuinState` are separate concepts so later rules can specialize occupancy and combat logic without leaking into the board graph itself.
- `CardState` tracks runtime instances separately from card definitions.
- `ActionLogEntry` records every applied state transition.

## Board Topology

Board construction is in `res://scripts/core/board/board_graph_builder.gd`.

- The board generator creates the 52-tile large-hex layout with row lengths `4,5,6,7,8,7,6,5,4`.
- Tiles are stored as axial hex coordinates.
- Vertices and edges are derived from tile corner geometry so the same topology code can support future seeded map generation.
- `BoardGraphUtilities` provides adjacency, connected-components, shortest-path, ring traversal, enclosed-region hooks, and path-distance helpers.

## Data Files

- Game configuration: `res://data/game/game_config.json`
- Content manifest: `res://data/content/v1/content_manifest.json`
- V1 content collections live under `res://data/content/v1/`

The content pipeline is manifest-driven. Cards, relics, chaos cards, virtues, terrain, kingdoms, banners, constructions, markers, and stage deck composition all live in external JSON. Runtime ownership and zones still live in `CardState`; immutable definitions and stage composition live in content data.

## Validation Model

Every player-facing action must go through the rules engine.

- Success path: returns `StateMutationResult`
- Failure path: returns `ValidationFailure`

This keeps the action surface stable for future hotseat, AI, replay, save/load, and multiplayer implementations.

## Adding New Content

1. Add or extend the relevant JSON file under `res://data/content/v1/`, or add a new expansion folder and manifest.
2. Reference new ids from `stage_decks.json`, terrain data, setup data, or future scenario data as needed.
3. Let `CardCatalog` validation fail fast on schema or reference issues before match boot.
4. Add canonical validation and resolution logic in the rules layer only when gameplay behavior changes.
5. Keep presentation text and metadata in data; keep gameplay consequences in rules code.

## Debugging Content

- `MainScreen` includes a content browser and validation panel for loaded collections, normalized entries, and warnings.
- `res://scripts/debug/content_validation_runner.gd` validates the full V1 dataset in headless runs or CI.

## Running

1. Open the project in Godot 4.x.
2. Run `res://scenes/main.tscn`.
3. The placeholder screen shows match summary, board counts, latest action result, and the action log.
