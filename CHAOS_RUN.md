# Chaos Run

The runtime now uses `scripts/core/chaos_run.gd`, extending the existing shop and combat architecture. Five active pets fight; three reserves keep permanent stats, copies and Seals. Reserve innate skills do not activate. Native dragging supports swaps and merges across both areas.

Runs end at 30 victories or zero hearts. Retirement at 10/20 is successful, and those achievements survive a later defeat. Every completed battle counts, including losses and draws. Nonterminal rewards resolve in order: opponent Relic spoils, a Relic choice every two battles, retirement, a pending marketplace visit, then shop. Exact choices and claim IDs persist.

Stars use equivalent copies: full level = 1 + floor((copies - 1)/2), with one gray progress star between levels. Each merge adds the entire donor copy count and half its current permanent ATK/HP, independently rounded upward, exactly once. Receiver bonuses remain; donor bonuses contribute through donor stats and are not copied again. Seal conflicts require an explicit choice. Unknown permanent modifier vocabulary is rejected rather than guessed.

Combat uses deep copies. Damage, temporary buffs and counters cannot alter permanent pets or pre-battle snapshots. Captures receive new local IDs and use pre-battle permanent values. Relics remain unique and uncapped by gameplay; the current content pool is finite. There are technical limits on copies, stats, snapshot size and simulation duration.

## Save migration

Schema 8 backs up older saves as `.pre-chaos-vN.bak` before writing the migration. Existing star-derived permanent values and bonuses are preserved, old progress is mapped to the new copy format, and pending legacy Relic choices are retained. No retroactive rewards are generated. Completed records are archived alongside the save in `.completed.json`. Claims roll back fully on save failure.

## Balance editor

Use the existing `tools/balance-editor/launch.cmd`. Global Balance exposes run limits, reserve count, copy progression, donor percentage, rounding, display threshold and local marketplace rules. Relic Rewards exposes battle interval, choice count and progression tier weights. Reward order and unique-only ownership are fixed supported policies, shown in the editor. Previews include 5, 10 and 100 stars. Legacy custom scaling retains its first three authored values, then uses base magnitude times completed stars; multiply metadata scales at all levels. Seal/Relic magnitudes remain unscaled.

## Verification

Automated suites: `test_chaos.gd`, `test_chaos_ui.gd`, `test_chaos_interactions.gd`, `test_relics.gd`, `test_seals.gd`, `test_star_scaling.gd`, `test_data_system.gd`, `test_data_migration.gd`, `test_hanging_drag.gd`, and `test_balance_server.py`.

Manual acceptance: drag active pets to reserves and back; purchase a Seal onto a reserve; cancel and confirm a conflicting-Seal merge; reach a marketplace, register a pet, then purchase it in a later run; reload pending rewards; inspect the Relic collection with more than five entries; retire at 10/20 or continue to 30. Check both 1280x720 and 1920x1080.

Ghost snapshots contain schema/ruleset/data versions, permanent active formation, copies, Seals, Relics, battle count and seed. Offline authored opponents are used today. Battle-count matching is prepared; online transport, accounts and remote matchmaking are not implemented.

Free opponent pet rewards were replaced by the [local marketplace](scripts/marketplace/README.md). Active save schema is now 10; prior pending pet choices are removed without new rewards.
