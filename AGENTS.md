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
- Nonterminal reward order is Battle Spoils, scheduled Relic, retirement, then shop. Spoils come only from the actual pre-battle opponent snapshot. Captures use permanent stats and new ownership IDs; full rosters require explicit merge/replacement. No terminal rewards.
- Quote prices before affordability checks; consume discounts only on successful transactions. Persist shop counters; reset battle counters per simulation. Preserve source/Relic/team/pet scope and event identity.
- Echo Clock repeats only explicitly eligible innate battle-start abilities, using original parameters and caster stars once. Never repeat Seal/Relic effects or recursively trigger bonus attacks.
- Preserve designer-edited canonical shop configuration rather than restoring legacy test defaults. Run `tests/test_relics.gd` and graphical `tests/test_relic_ui.gd`, plus affected data/combat/editor suites.

## Chaos saves and verification

- Runtime uses `scripts/core/chaos_run.gd`; save schema 8 backs up legacy saves before converting copies and materializing their existing permanent stats. Never grant retroactive rewards.
- Combat uses deep copies of active pets; temporary buffs, damage and counters never enter persistent pets or captured rewards.
- Validate ghost schema, ruleset, data version, unique IDs and technical bounds. Online transport is not implemented; keep snapshots ready for future battle-count matching.
- Save reward claims atomically and restore the complete prior state on failure. Archive completed runs with their final snapshot.
- Run `tests/test_chaos.gd`, graphical `tests/test_chaos_ui.gd`, affected Relic/data/scaling suites and balance-editor tests for Chaos changes. Legacy tests asserting the replaced three-star/ten-win rules need updated fixtures.
