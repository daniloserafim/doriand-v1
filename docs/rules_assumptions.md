# Rules Assumptions

This file records localized assumptions made to keep implementation moving without blocking on unresolved design questions.

## Board Shape

- Interpreted "outer sides have lengths 4 and 5" as the common 52-hex large-hex profile with row lengths `4,5,6,7,8,7,6,5,4`.
- Tiles are represented in axial coordinates and generated procedurally.

## Match Start

- `initial_roll` is treated as a match-scope setup action instead of one submitted separately per player.
- Kingdom identities are randomly assigned from a fixed pool of six kingdom ids at the same time setup order is rolled.
- Setup order is resolved by 1D20 rolls with rerolls only for tied players until a strict order exists.
- Relic choice and relic-host assignment both proceed in forward setup order; only tower placement uses reverse order.

## Turn Model

- The authored main loop is five numbered stages after setup: `stage_1` through `stage_5`.
- Each turn resolves in this canonical order: turn roll, event resolution, standard draw, strategy phase, exactly two mandatory hand-card uses, then queued draft pass.
- Draft passing is resolved simultaneously when the round wraps, not immediately after each player acts. This keeps hotseat play from creating duplicate live hands mid-round while still preserving the reverse-direction draft rule.
- The active player must reach the exact hand-size target before ending the turn: one fewer hand card than they started that turn with.
- `turn_number` increments every time a player ends a turn.
- `round_number` increments when the stage turn order wraps and queued draft hands are delivered.

## Validation Stubs

- Actions requested in the brief exist in the canonical validator surface today.
- The foundations originally stubbed most action contracts. The current pass authors combat, expeditions, exploration, conquest, flee, and attack resolution directly in the canonical validator and resolver while some non-combat actions remain intentionally stubbed.

## Cards

- Content definitions stay external in JSON and runtime card instances are generated for both player-owned and common-deck cards.
- Common decks are data-driven through manifest-backed stage and deck content: standard, impulse, relic, sentinel, chaos, and the common cemetery zone.
- Impulse cards are seeded into each player's grimoire and do not circulate through the drafted hand.
- Stages 2 through 5 reuse the stage-1 standard pool and only override per-instance `stage_level` metadata.
- Artifact `size_requirement` is interpreted as a minimum creature size. This was necessary because the brief specified a size gate but not whether it was minimum, maximum, or exact match.
- Morphology is modeled as both descriptive features and slot capacity. Support-card compatibility checks enforce slot counts, not just feature tags.
- Fortress upgrade classes `bastion`, `garrison`, and `works` are treated as fortress-bound; `mandate` and `pact` are treated as kingdom-pact-bound.
- Because the repository did not include a separate authoritative source packet for all requested level-1 content, V1 content beyond the legacy placeholder ids was authored directly into the external dataset with balance/style assumptions kept conservative and documented here.

## Stage Capacities

- Capacity rules are externalized per stage for `inventory`, `grimoire`, `fortress`, `dungeon`, and `pact`.
- The current rules layer validates that those capacities exist and stay data-driven even where concrete gameplay spend/equip actions are still stubs.

## Terrain Markers

- The marker-back spiral order is deterministic from a seeded random outer-ring start tile.
- Because the brief specifies the final number distribution but not a bespoke reveal sequence, marker fronts are assigned to backs in ascending numeric blocks: `2,3,4,5,9,10,11,12` with the required counts.

## Ruin And Fortress Spacing

- "At least 2 path edges away" is interpreted as shortest vertex-path distance `< 2` being illegal, so exactly two path edges apart is allowed.

## Starting Resources

- Each tower grants one starting resource for every adjacent terrain using that fortress's configured production choice.
- Terrain outputs are currently mapped to the visible shorthand resource set: `AG, BA, CR, GA, MA, MI, PE, PX, DM, ES, OU, RU, SR, PD`.
- A minimal food-payment convention was introduced for future costs: `AG` and `BA` both count as food without replacing the visible resource ids.

## Timers

- The canonical timer state remains deterministic, but the current hotseat UI drives the one-minute turn countdown locally and dispatches timeout resolution back through the rules layer.
- Combat pauses the main timer and returns control to the interrupted map-turn phase after combat cleanup.
- Timeout auto-resolution is conservative: unresolved mandatory card-use debt is satisfied by randomly selling hand cards to the common cemetery for `1 OU` each until the required hand reduction is met.

## Combat Layer Assumptions

- Because the repository still had no authored persistent creature-board placement, combat availability is derived from owned creature cards that are still in live zones; persistent collapse, bravery, dungeon placement, and artifact bindings are tracked separately in player creature records.
- Collapsed creatures may still defend as guardians and begin that defense with half life rounded down, but they cannot be chosen as attacking participants for conquest.
- Artifact equipment is auto-bound greedily at combat start from owned compatible artifact cards because no standalone equip phase existed yet outside combat.
- Kingdom virtues are implemented as once-per-combat rules effects mapped from the kingdom virtue ids, with explicit marker-based effects in the combat helper.
- Combat creature stats are derived deterministically from size, morphology slots, and emblem/features because the external content data does not yet ship authored life, defense, agility, intelligence, or attack-dice values.
- "Nearest vacant fortress" is interpreted as the closest owned fortress with no creature record already occupying that fortress slot; dungeon capacity uses the stage capacity profile when available and otherwise falls back to the player's setup dungeon slot count.
- Betting winnings are distributed proportionally in `OU` across the winning bettors after their original advanced-resource stakes are returned, with the total bonus capped by the lesser of the winner-side and loser-side total gold value.
- Sentinel treasure resolution currently uses a 1D20 reward table to map the spoil into one advanced resource because the repository did not contain a more specific authored treasure table.

## Banners

- `Paladin` and `Merciless` are persistent achievements once earned.
- `Expansionist`, `Unifier`, and `Glorious Soldier` are recalculated from live state and leave the banner unassigned on ties instead of inventing an arbitrary tiebreak.
- `Exploratory Campaign` is treated as the ruin-facing UI/rules entry into sentinel combat, while the lower-level conquest pipeline still supports ruin targets for deterministic smoke coverage and shared takeover helpers.

## Scoring

- Final scoring is now `data-driven` for relics and tracked banners through each definition's `vp_value` field.
- Until authored values replace them, V1 banner and relic entries use a conservative placeholder of `3 VP` each in content data.
- Advanced-resource scoring uses the authored MVP conversion brief directly: `5 OU = 1 VP`, `3 DM = 1 VP`, `2 RU = 1 VP`, `1 ES = 1 VP`, and `3 PD = 1 VP`.
- Fortress scoring counts `tower = 2 VP` and `castle = 3 VP`; camps do not score on their own at endgame.
