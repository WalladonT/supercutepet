# Project: Super Cute Pet

## Development Environment

- Engine: Godot 4.6.3
- Language: GDScript
- Project root: `D:\Godot_Game\supercutepet`
- Godot MCP is installed and connected. Check its connection status in each session before relying on it.
- The game is a cute 2D roguelike auto-battler.

## Godot MCP Usage

1. Prefer Godot MCP tools for inspecting scenes, node trees, resources, and editor state.
2. Use Godot MCP to inspect existing scenes before making significant changes.
3. Use direct file editing for ordinary GDScript changes when more efficient.
4. For UI changes, capture and inspect screenshots using Godot MCP.
5. After modifying scenes, validate them through Godot.
6. Run the game and check runtime errors after implementing gameplay changes.
7. Use runtime debugging tools when available.
8. Fix discovered errors before reporting completion.
9. If MCP tools are unavailable, use Godot CLI validation as a fallback.
10. Never claim a feature was tested unless it was actually verified.

## Game Design Rules

- Preserve the existing eight cute round pet sprites.
- Use procedural animation: bouncing, wobbling, squash/stretch, and simple effects.
- Do not introduce traditional frame-by-frame animation unless explicitly requested.
- Combat follows a Super Auto Pets-style automatic, front-to-back system.
- Teams contain five active pets and three reserve pets. Only active pets enter combat; reserve innate abilities remain inactive.
- Each pet has three permanent Seal slots, one per tier I/II/III. Seals cannot be removed, replaced, swapped, or transferred. Purchase directly by dragging onto a pet for the effective gold price, without a purchase button or confirmation dialog; no active equipment inventory.
- Pets can be rearranged using drag-and-drop. Show the formation right to left, with front slot 1 on the right, matching battle.
- Merge matching pets at any star level. Full stars = 1 + floor((copies - 1) / 2), with a gray progress star for the intervening copy. No gameplay star cap; enforce configured technical bounds.
- Add the donor's entire copy count and ceil(50% of each current permanent donor stat) exactly once. Preserve receiver bonuses; donor stat bonuses contribute through current stats, not a second copied modifier. Never recalculate merged stats from base-star multipliers.
- Preserve target position and nonconflicting Seals. Conflicts require exactly one Seal per tier; cancellation leaves both pets unchanged. Merge atomically and consume unselected Seals.
- Shops have three levels, upgraded for base costs 8 and 14 gold. Reduce the active price by 2 each subsequent round to a 2-gold minimum; reset the schedule on upgrade and allow one upgrade per shop phase.
- Preserve rarity eligibility and weighted draws: Level 1 Common only; Level 2 Common/Rare 70/30; Level 3 Common/Rare/Epic 50/35/15. Rarity does not change existing base stats or abilities.
- Shop capacity is 3/4/5 offers by level. Upgrades append new offers immediately without replacing existing offers or filling purchased holes. Category weights are 65% pets / 35% Seals. Conditional Seal tier weights are 100% I; 35/65% I/II; 10/25/65% I/II/III. Keep weights data-driven and seeded.
- Save version 5 archives the complete pre-Seal save and refunds legacy equipped/stored items at 3 gold each; never silently map equipment to Seals. Team snapshots include formation, stars, all three Seal slots, and combat ruleset version.
- Entire-shop freeze is free, blocks reroll, preserves unsold offers for one transition, fills purchased holes next shop, then resets. Persist freeze, offer identities, shop discounts and merge progress; preserve older saves through migration.
- Chaos runs end at 30 victories or zero hearts, with optional successful retirement at 10 and 20 wins. Retain earned milestones after later defeat. Count all completed battles separately from wins.
- Do not introduce cards, manual combat, or AI programming unless requested.

## Code Quality

- Keep combat simulation separate from visuals.
- Prefer data-driven pet and Seal definitions.
- Use typed GDScript when practical.
- Reuse existing components instead of duplicating systems.
- Maintain deterministic combat behavior.
- Preserve save-data compatibility when possible.
- Avoid unrelated refactoring.

## Visual Design

- Cute pastel 2D style.
- Round chubby animal characters.
- Clear ATK and HP indicators.
- Use the supplied triangular Seal artwork: blank empty sockets, gray Tier I, light-blue Tier II, gold Tier III. Keep detailed pet/Seal/offer information in reusable hover panels; contextual controls appear only for selected pets.
- Completed stars are gold, with one gray progress star between full levels. Above the configured threshold use a compact numeric star display; exact copy counts belong in tooltips.
- Support 1920x1080 and 1280x720.
- Use the user's reference screenshots as layout inspiration when available.
- Do not replace existing pet artwork without permission.

## Required Workflow

For every significant development task:

1. Inspect the relevant existing scenes and scripts.
2. Make a focused implementation plan.
3. Implement the requested changes.
4. Validate scripts and scenes.
5. Run relevant tests.
6. Launch the game if runtime testing is needed.
7. Capture and inspect screenshots for visual changes.
8. Fix any discovered errors.
9. Report what was changed, what was tested, and any remaining issues.

Avoid unnecessary questions when the existing project provides enough information.

Do not modify files outside this project unless explicitly necessary and authorized.

## Canonical Data and Balance Editor

- Runtime pets, Seals, abilities, economy, stars and shop settings come from data/*.json; do not add parallel hardcoded definitions.
- Preserve stable IDs and schema versions. Disable content used by saves rather than deleting it.
- Register genuinely new effects explicitly in GDScript and in data/effects.json with parameter schemas, compatible triggers and tests. Never evaluate code from data.
- Use the local editor in tools/balance-editor for designer changes. Reload validated data only at startup or the development main menu.
- Run tests/test_data_system.gd and tests/test_data_migration.gd for data/ability changes, plus affected gameplay suites. Server changes require tests/test_balance_server.py.
- See data/README.md for event timing and tools/balance-editor/README.md for operation and compatibility limits.
- Innate skill magnitudes use per-parameter scaling metadata and the caster's star level through scripts/combat/ability_scaling.gd. Seal sources remain unscaled; legacy absent metadata means none. Keep runtime, tooltips and editor previews on this shared resolver. Run tests/test_star_scaling.gd for these changes.


## Relics

- Keep Relic definitions/reward settings in `data/relics.json` and `data/relic_rewards.json`, using the shared AbilityExecutor and registered effects. Relic magnitudes never scale with pet stars.
- Relics have uncapped unique ownership. Offer configured choices every two completed battles, including surviving losses and draws. Tier weights follow battle-count progression in data. Persist exact offers and claim IDs.
- Nonterminal reward order is pool Relic spoils (starting after completed stage 10), scheduled Relic, retirement, any pending marketplace visit, then shop. Free opponent pet rewards and capture placement are removed. No terminal rewards.
- Quote prices before affordability checks; consume discounts only on successful transactions. Persist shop counters; reset battle counters per simulation. Preserve source/Relic/team/pet scope and event identity.
- Echo Clock repeats only explicitly eligible innate battle-start abilities, using original parameters and caster stars once. Never repeat Seal/Relic effects or recursively trigger bonus attacks.
- Preserve designer-edited canonical shop configuration rather than restoring legacy test defaults. Run `tests/test_relics.gd` and graphical `tests/test_relic_ui.gd`, plus affected data/combat/editor suites.

## Chaos saves and verification

- Runtime uses `scripts/core/marketplace_run.gd`, extending `historical_run.gd` and `chaos_run.gd`. Save schema 10 adds marketplace state; schema 9 journals local-history writes and backs up older saves before migration. The schema-8 Chaos migration still materializes legacy permanent stats. Never grant retroactive rewards or fabricate historical battles.
- Combat uses deep copies of active pets; temporary buffs, damage and counters never enter persistent pets or marketplace snapshots.
- Validate ghost schema, ruleset, unique IDs, content references and technical bounds. Ordinary data/balance revisions remain compatible: preserve recorded permanent stats while resolving current compatible effects. Local matching uses round number, excluding the current run. Online transport is not implemented.
- Save reward claims atomically and restore the complete prior state on failure. Archive completed runs with their final snapshot.
- Run `tests/test_chaos.gd`, graphical `tests/test_chaos_ui.gd`, affected Relic/data/scaling suites and balance-editor tests for Chaos changes. Legacy tests asserting the replaced three-star/ten-win rules need updated fixtures.

## Editable UI scenes

- UI appearance is owned by `scenes/screens/*.tscn`, shared `scenes/components/*.tscn`, and `assets/ui/pastel_theme.tres`. Gameplay behavior remains in GDScript. See `scenes/README.md` for editing and binding contracts.
- Preserve manual positions, sizes, anchors, spacing, textures, fonts and theme overrides. Inspect the current scenes before changing them; never regenerate scenes or recreate static UI hierarchies in runtime code.
- Reuse PackedScene components for pets, offers, rewards, tooltips and dialogs. Instantiate only variable content and transient feedback. Keep stable node names in sync with controller bindings.
- Runtime visual changes require a concrete dynamic reason: data-bound text/content icons, occupied/selected/disabled states, container layout or animation. Do not reset authored layout during initialization. Keep pet animation on `Motion`; edit its `Portrait` child for persistent art transforms.
- Previews must be serialized sample content or safe drawing-only tool scripts. Never run transactions, combat or save/load from editor previews. Remove `preview_only` rows before binding runtime data.
- Use Godot MCP for scene inspection and screenshots when connected. Do not redesign unrelated UI while implementing gameplay features.
- Run graphical `tests/test_scene_ui.gd` and `tests/test_scene_shop_input.gd` for scene-binding changes, plus affected existing interaction/UI tests. These verify saved manual edits, previews, dynamic offer counts and purchases. Use an isolated `.qa` APPDATA directory for game tests.

## Local historical ghosts

- See `scripts/history/README.md` for schemas, storage, transaction recovery, compatibility and statistics. Settings live in `data/history.json`; bump its `balance_revision` for meaningful gameplay changes only.
- Commit the shop-finalized permanent player snapshot and independent opponent/seed to the active checkpoint before publication or combat. Apply queued history writes idempotently; never discard pending work on new-run replacement.
- Prefer exact-round eligible ghosts, then configured nearby rounds, then existing premades. Exclude current-run, disabled and incompatible ghosts; avoid repeats when alternatives exist. Never use win rate or team strength to weight selection.
- Keep immutable snapshots, management flags, compact statistics and completed runs separate. Deletion/pruning must preserve aggregate statistics, run history and committed opponents. Destructive UI actions require count-bearing confirmation.
- Count finalized outcomes from the ghost's perspective; each pet/Seal/Relic definition contributes once per ghost team per battle. Preserve lifetime and revision buckets, show samples and N/A for zero encounters.
- Run History is normal UI; Ghost History requires both an actual debug build and its configuration gate. No networking or HTML Ghost Editor. Preserve editable scene ownership and existing manual layouts.
- Run `tests/test_local_history.gd`, `tests/test_history_recovery.gd`, `tests/test_history_integration.gd` and graphical `tests/test_history_ui.gd`, plus affected Chaos/combat/data/scene suites, in an isolated `.qa` profile.

## Presentation and game juice

- See `scripts/presentation/README.md` for tuning, audio event IDs and verification. Shared configuration is `resources/presentation/game_juice_config.tres`; editable effects are in `scenes/vfx`.
- Consume combat snapshots/events for feedback; never execute gameplay from animation callbacks or share combat RNG with decorative effects. Keep actual damage/stat text consistent with snapshots.
- Preserve authored Motion/Portrait transforms, cancel superseded tweens, bound transient effects and honor reduced motion. Keep presentation preferences separate from run saves.
- Missing optional SFX must remain safely silent. Preserve the three supplied music tracks and single music-player behavior.
- Game Juice Lab requires a debug build and must never write run/history/statistics data. Run `tests/test_game_juice.gd`, `tests/test_music.gd`, and affected graphical scene/input/battle suites in isolated `.qa` APPDATA for presentation changes.

## Local pet marketplace

- See `scripts/marketplace/README.md`. Configuration lives in `data/balance.json.marketplace` and Global Balance in the existing editor. Keep 30-win completion and 10/20 retirement; market visits default to 6/12/18/24 victories only.
- Marketplace visits share one upcoming-shop budget and shop-entry event. Preserve exact offered IDs, transaction limits and completed visits across reloads. Never reroll, fabricate listings or mix milestone pools.
- Registering an active pet removes it for no gold only after confirmation; protect the last active pet. Purchases use raw listing price, existing merge/Seal conflict rules and no shop discounts. Marketplace-origin flags survive merges and serialization; no resale.
- Use the independent local repository, durable run receipt and recoverable pending journal. Recover before new runs, queries that expose availability, transactions or maintenance. Preserve sold receipts and historical prices; deleted listings are tombstones.
- Do not implement online transport, premium currency or cosmetics. Local records are not trusted online evidence.
- Run `tests/test_marketplace.gd`, `tests/test_marketplace_recovery.gd`, graphical `tests/test_marketplace_ui.gd`, balance-server tests and affected history/Chaos/scene suites in isolated `.qa` profiles.

- Draws count as player victories for run progression, rewards, marketplace milestones, history and result presentation (`data/balance.json.draw_counts_as_win`). Preserve raw simulator draws for combat diagnostics; previously saved history is not rewritten.

- Automatically upgrade shops when the discounted cost reaches zero, before new shop rolls; preserve freeze and one-upgrade-per-round rules. Pet purchases land at their destination with recruit bounce, without a travel tween.

- Pet classes live in balance.pet_classes and pets[].classes. Active pets count once per class; highest threshold replaces lower tiers, different classes stack. Apply fixed team bonuses before battle-start abilities through shared modify_stat; never persist them. Effects may filter targets with target_class. Run tests/test_pet_classes.gd plus data/scaling/Relic/history tests when changing this system.

- Pet rarities: Common/green, Rare/light blue, Epic/purple, Legendary/orange, Mythical/red. Reusable pet ground shadows show rarity; preserve star colors. Shop weights remain data-driven; empty Legendary/Mythical pools warn and are excluded. Existing pet assignments remain designer-owned.

- Battle playback supports Pause/Resume with live cumulative performance and scrollable logs. Retain the battlefield after completion/skip for inspection; Continue goes directly to rewards/shop or final run summary. Combat metrics are presentation-only on cloned pets, never saved permanent stats. Detailed logs remain session-local. Run tests/test_battle_metrics.gd and test_scene_battle_ui.gd for changes.
