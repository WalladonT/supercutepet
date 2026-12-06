# Local ghosts, completed runs, and development statistics

The game uses `scripts/core/marketplace_run.gd`, which extends `historical_run.gd` and the existing Chaos run. Combat, rewards, economy, pet art, shop layouts and the HTML Balance Editor retain their existing behavior. New screens are authored Godot scenes.

## Player workflow

- Every committed battle publishes one immutable copy of the player's active formation after `shop_leave`, before battle-start abilities. Wins, defeats and draws all publish a snapshot.
- Future runs first draw from enabled, compatible ghosts with the exact round number. If none exist, the configured nearby-round window (default ±1) is used. If still empty, the existing premade enemy generator supplies the opponent.
- The current run is always excluded. Previously encountered ghosts are avoided when another candidate exists in the selected round pool. Selection is seeded and independent of team strength or performance statistics.
- The active save contains the complete chosen opponent and combat seed. Restarting resumes that choice, including after its repository record is deleted.
- `Run History` is available from the main menu in all builds. `Ghost History` requires a debug/development build AND `development_ui: true`. Direct controller navigation also checks the gate; release builds continue recording and matching ghosts normally.

## Storage and schemas

All normal runtime records live under `user://history/` (on Windows, normally `%APPDATA%/Godot/app_userdata/Super Cute Pet/history/`). Test runs use isolated `.qa` profiles. Nothing is uploaded.

| Path | Purpose |
| --- | --- |
| `identity.json` | Random persistent local player ID |
| `ghosts/index.json` | Enabled flags, round/time/run metadata and per-run publication high-water marks |
| `ghosts/<ghost-id>.json` | Immutable snapshot, schema 2 |
| `statistics/ghost_statistics.json` | Compact outcome counters, revision/round/definition buckets and result high-water marks |
| `runs/index.json` | Bounded completed-run records independent of ghost retention |

Ghost IDs are SHA-256 of the attempt ID; an attempt is `<random-run-id>:<battle-sequence>`. Player and run IDs use 128 random bits. Timestamps are UTC ISO strings ending in `Z`.

A schema-2 snapshot contains `id`, `run_id`, `attempt_id`, `sequence`, `player_id`, `display_name`, `created_at`, `round`, `battles`, `wins`, `hearts`, `shop_level`, `game_version`, `balance_revision`, `data_version`, `ruleset`, `seed`, `team`, `reserve`, `relics`, `persistent_relic_state` and `combat_config`. Array position preserves formation; index 0 is the front, drawn on the right. Pet records include stable definition/instance IDs, copies, stars, permanent ATK/HP, bonus ATK/HP, modifiers and the three tier-specific Seal IDs. Copies encode progress toward the next star. Only the five active pets fight. Reserve innate abilities stay inactive.

Persistent pet serialization excludes damage, temporary buffs, shields, counters, animation state and nodes. Currently there is no persistent combat Relic state beyond owned IDs, so `persistent_relic_state` must be empty. Unsupported state is rejected instead of silently interpreted. Enemy runtime pet IDs are namespaced to prevent collisions with IDs from another run; reward snapshots retain the original IDs and permanent values.

Completed records contain run ID/start/end, result, W/L/D, completed battles, earned milestone, remaining hearts, shop level, final permanent active/reserve roster, Relics, balance/game version and opponent summaries. Champion, defeat and voluntary milestone retirement use the existing completion flow. There is no separate explicit abandon action in the current game, so no new abandonment mechanic was added. Starting a new run first retries pending history work rather than discarding it. Historical runs that predate this feature are not fabricated retroactively.

## Crash recovery

Active save schema 9 adds a `history` section to the Chaos checkpoint. Versions 8 and older receive a byte-preserving `.pre-history-vN.bak` before migration; older Chaos/Seal migrations retain their own backups. This does not grant rewards or generate old battle snapshots.

The active checkpoint is the transaction journal. It stores pending publication/statistics/archive requests before applying them to separate repositories. The journal is cleared only after writes succeed. If an acknowledgment is lost, publication/result high-water marks and run IDs make retries idempotent. Results are persisted before visual playback, matching the existing game flow; closing during animation does not undo an already finalized simulation. An interrupted unresolved checkpoint adds no completed-encounter count.

History JSON writes use a flushed temporary file, a last-valid `.bak`, then replacement. Readers validate structures and recover valid backups. If both copies of a management/statistics index are corrupt, writes fail closed and files remain for repair; the game reports the pending-work warning. Do not manually remove deduplication high-water marks. Completed aggregates remain available after deleting or pruning ghosts, as do independent committed opponents and run records.

## Configuration and balance compatibility

`data/history.json` is the canonical history configuration. It is deliberately separate from the existing HTML balance-editor documents; no Ghost Editor or new HTML tabs are added.

- `ghost_matchmaking`: enabled, nearby-round window/switch, repeat avoidance, premade fallback and retention caps.
- `ghost_statistics`: enabled, revision tracking and low-sample threshold.
- `development_ui`: additional debug-build gate.
- `balance_revision`: manually increment for meaningful gameplay/effect changes, not artwork or layout changes.
- `game_version`, `display_name`: snapshot metadata. Custom per-ghost naming/editing is not supported.

Defaults retain 100 ghosts per round, 2,000 total ghosts and 100 completed runs. Pruning prioritizes incompatible ghosts, then disabled ghosts, then active ghosts; each group is oldest-first. Zero limits disable retention for that category. Aggregate counters and small per-run deduplication metadata persist; raw combat event logs are not retained by this system.

Permanent recorded stats are authoritative; reconstruction never multiplies them again or rebuilds them from current base stats. Current compatible innate/Seal/Relic abilities, triggers, star scaling, visuals and descriptions are resolved through the existing catalog and shared executor. Ordinary balance/data-version changes do not invalidate ghosts. Unknown schema/ruleset/star rules, removed definitions, malformed metadata, duplicate pet IDs or out-of-bounds permanent values make a ghost incompatible with an inspectable reason. Disable old definitions instead of deleting IDs used in saves. A resumed unresolved battle uses current compatible definitions; its finalized statistics are labeled with the revision actually used.

For future exports, include `data/*.json` as non-resource files, including `history.json`, just as the other canonical data requires. No export preset or packaged release was created by this update.

## Statistics definitions

Counters increment only when a local historical opponent receives a finalized result. A player victory is a ghost defeat; a player defeat is a ghost victory. Win/loss/draw rates divide by all encounters, including draws. Zero encounters displays `N/A`. Every rate is accompanied by its sample count.

Lifetime sums revision buckets. Filters support a particular round and lifetime/current/older balance revisions. Round statistics are attributed to the recorded ghost's round (a nearby match can have a different player round). Per-pet, Seal and Relic results count each distinct definition once per participating ghost team per battle. These are team-presence observations, not causal estimates of individual strength. Multiple matching pets never multiply a win observation.

Stored-team counts and average pet stars/ATK/HP describe the current retained pool; battle counters include deleted and pruned ghosts. Overview's `Pool` is enabled compatible / all stored ghosts. Average pet stars averages the species within each team, then across containing teams. Winning-survivor averages use the simulated surviving enemy pets. Battle wall-clock duration and run playtime are not measured, so duration displays `N/A`; playback speed would make animation timing a misleading combat metric.

## UI ownership and management

- `scenes/screens/run_history.tscn`: completed run list, final formation, Seals, Relics and opponent history.
- `scenes/screens/ghost_history.tscn`: Overview, Ghost List and Balance Statistics tabs.
- `scenes/components/{ghost_detail_panel,ghost_history_entry,ghost_statistics_row,history_pet,history_pet_mini,run_history_entry}.tscn`: reusable rows and pet previews.
- `assets/ui/history_theme.tres`: styles scoped to these screens; existing scene layouts/themes are not reset.

Keep these node names stable for bindings. Lists instantiate only variable row content; all static controls are serialized. Existing pet, star, Seal, Relic, hover and resource-bar components are reused. Editor previews do not run transactions or read/write history.

Ghost List filters round, enabled status, compatibility, minimum encounters and statistics revision. Sorts include newest/oldest, round, ATK, HP, encounters and win rate. Lists are paged in groups of 30. Detail panels show original identities, permanent formation, stars, Seals, Relics, compatibility reason and performance. Disable/enable is immediate and persistent. Individual deletion and bulk deletion by round/disabled/incompatible/all require a confirmation displaying the affected count. Cancellation changes nothing.

## Verification

New suites:

- `tests/test_local_history.gd`: snapshots, multi-run matching, persistence, outcomes, compatibility and terminal records.
- `tests/test_history_recovery.gd`: selection determinism/stat independence, retention, corrupt index fallback, failed writes/replayed acknowledgments, shop-finalization timing, updated enemy abilities/stars/Relics, actual-opponent spoils and v8 backup migration.
- `tests/test_history_integration.gd`: three complete simulated runs with restart at every committed battle, actual reward transitions and independent encounter counts.
- Graphical `tests/test_history_ui.gd`: lists, detail binding, filters, deletion/cancellation, sample counts, release gate and both target resolutions.

Also run the existing Chaos, Relic, scaling, data/migration, scene-binding, native shop-input and battle-playback suites. Isolate `APPDATA`/`LOCALAPPDATA` to the project's ignored `.qa` directory and set `PET_QA_OUTPUT` there before running game tests. Godot MCP can inspect both new scenes and capture their editor/runtime views.


Verified on Godot 4.6.3: local history 50 checks; recovery/edge cases 63 checks; three-run integration 136 checks across 21 actual simulated battles and 12 historical encounters; graphical history 20 checks. Existing suites passed: Chaos 168, Relics 215, scaling 114, data 46, migration 160 comparisons, scene binding 39, native shop input, full local-ghost battle playback, Chaos UI and Relic UI. All 10 balance-server tests passed with localhost networking enabled. MCP runtime/property verification passed with zero runtime errors; runtime and 2D editor captures were inspected. Release gating was tested through the controller's false development flag in a debug engine; no packaged release export was produced.

Marketplace update: active schema 10 wraps these history fields unchanged. Marketplace listings/receipts have independent storage; see `../marketplace/README.md`. Free opponent pets are removed; opponent Relic rewards remain.
