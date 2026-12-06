# Local Pet Marketplace

## Player flow

Free opponent pet rewards and their capture destination screen are removed. Opponent **Relic** spoils remain, as do scheduled Relics and 10/20-win retirement. Runs still finish at 30 victories or zero hearts.

Victories 6, 12, 18 and 24 queue independent marketplace visits. Losses/draws never queue them. Existing rewards resolve first, then the upcoming shop initializes its normal gold, offers, freeze transition and shop-entry effects once. The marketplace opens using that budget. Continue marks the visit complete and opens the prepared shop without refilling gold or repeating effects. A 7-gold purchase leaves 3; a 10-gold purchase leaves 0. Legitimate existing gold effects remain supported. No marketplace appears at 30 victories.

Each visit defaults to one registration, one purchase and up to five previously registered offers. Empty pools remain empty. Registration and purchase are independently optional. Offered IDs, allowances, pending milestones and completed visits persist; screens and reloads never reroll them.

Registration selects an **active-team** pet, previews its permanent configuration, asks for an integer seller price (default 5, range 1–10), and requires confirmation. At least one active pet must remain. The original is removed for no gold, with no cancellation/reclaim mechanism. Reserve pets can first be moved into the active formation in the normal shop; registration itself is restricted to the current active team.

Purchases require confirmation showing price, current/remaining gold and an active or reserve destination. Empty placement and matching-species merges use existing permanent stat/copy calculations and Seal conflict resolution. Different species are never overwritten. All Seal decisions precede payment. Marketplace purchases do not consume normal shop discounts, free purchases or shop transaction hooks. Purchased pets and any merges involving them retain `marketplace_origin: true`, blocking resale.

## Architecture / files

- `scripts/core/marketplace_run.gd` extends `historical_run.gd`: progression, visit state, registration/purchase validation and run integration.
- `scripts/marketplace/marketplace_repository.gd`: replaceable local provider for identity, immutable listing snapshots, eligibility, seeded selection, transactions, recovery, statistics and maintenance. No remote provider is implemented.
- Existing `Catalog.permanent_copy`, Ghost validation, Chaos merge and Seal resolution are reused; there is no parallel stat formula.
- `marketplace_screen.gd` and `marketplace_history_screen.gd` bind editable scenes. Existing music, animations, flying items, particles and gold pulses provide feedback after transactions.
- `scenes/screens/marketplace.tscn`, `marketplace_history.tscn`; reusable `scenes/components/marketplace_offer.tscn`, `marketplace_team_slot.tscn`, `marketplace_confirmation_dialog.tscn`. Existing authored screens were not regenerated. The obsolete `capture_placement.tscn` and its controller methods were removed. Shared pet/reward/Seal components remain.

## Storage and compatibility

Production data is under Godot `user://marketplace/` (resolve using Godot's user-data folder):

- `identity.json`: stable local seller/buyer ID and display name.
- `listings/<32-character-id>.json`: one listing per file, with last-valid `.bak` and temporary replacement writes.
- `transactions/<transaction-id>.json`: independent, completed purchase receipts.
- `pending.json`: at most one recoverable operation journal; removed after acknowledgment.

Listings store ID, seller ID/name, source run ID, registration time, victory milestone, round, tier, price, status, snapshot schema 1, combat ruleset and balance revision. Pet snapshots preserve species, recorded permanent base/bonus ATK/HP, exact copies, full stars, three Seals and marketplace provenance. Current persistent modifier vocabulary is empty custom modifiers plus stat bonuses/Seals. No combat HP, temporary buffs/counters, Relics, nodes or animation state is copied.

Abilities, scaling descriptions and artwork resolve from current compatible definitions. Recorded stats are never rebuilt from new base values or scaled again. Disabled/missing content, bad schema/ruleset, malformed pets or changed milestone-to-tier mappings exclude a listing and expose its reason in development inspection. A corrupted listing does not clear the repository. Sold transaction receipts override stale available listing backups, preventing resale after listing-file corruption.

Available over-cap prices are migrated to the configured maximum (10 by default), with previous/current values and timestamp recorded on the listing and a UI migration message. Completed transaction prices remain unchanged. Maintenance uses deleted tombstones, retaining registration metadata and completed receipts; it never restores a pet.

Active save **version 10** adds `market` (pending/completed milestones, current visit, operation receipts). Version-9 saves receive `.pre-market-v9.bak`; earlier history/Chaos migrations retain their existing backups. Pending obsolete pet choices are removed, with any opponent Relic choices preserved. Migration grants no retroactive marketplace visits or rewards. Ghost snapshots/history remain independent and unchanged. Starting a new run or deleting ghost history does not clear the marketplace.

## Transaction protocol

All validation and Seal decisions happen before mutation. Prepare a unique operation journal, then atomically replace the active run checkpoint containing the final team/gold/allowances and operation receipt. Only then publish the listing/sale and independent purchase receipt. Publication is idempotent by operation/listing/transaction ID.

On recovery, the durable run receipt decides the operation: absent receipt means the prepared transaction never charged/removed anything and is aborted; present receipt means finish publication without applying the run mutation again. A failed checkpoint write leaves the original run untouched. Publication failure after checkpoint commit is a committed operation awaiting recovery, not a second purchasable listing. Recovery runs before loading, new-run replacement, transactions, maintenance and visit opening. A damaged journal blocks those operations instead of silently resetting data.

This is a **single-game-process local prototype**. Concurrent writers from multiple game instances, malicious local file edits, manual restoration/deletion of checkpoints during an interrupted transaction and filesystem/hardware failure beyond atomic file replacement are not a secure economy. Do not treat these records as trusted online evidence. A future server must own identity/authentication, snapshot eligibility, inventory removal, listing price/status, tier/current-run restrictions, atomic charging/ownership, operation idempotency, sale receipts and any cosmetic-only reward issuance. No network, premium currency, cosmetic, fee, expiry, auction or reroll implementation exists here.

## Configuration and development UI

`data/balance.json.marketplace` and `maximum_gold_capacity` are exposed in the existing Balance Editor under Global Balance. Schema and semantic validation require unique ascending positive milestones below run completion, valid nonnegative counts, and integer price bounds/default within gold capacity. Fixed unsupported policies remain false; registration fee stays zero and price increment one. Existing shop configuration remains designer-owned.

Debug builds expose **Marketplace History** in the main menu. It shows registration/availability/sales/incompatibility counts, purchase counts and price averages; all four tiers show availability/sales, average stats/stars, purchase price and frequent registered/purchased species. Zero-sample averages show N/A. Inspect listings, delete one available listing, clear incompatible records, clear a tier or all available listings with count-bearing confirmations. Sold receipts cannot be deleted by these controls. Release navigation is gated by the actual debug build and development flag.

## Verification (2026-12-06)

All game tests ran with APPDATA/LOCALAPPDATA isolated under `.qa`; marketplace fixtures use unique directories and do not populate the player's real market.

- `test_marketplace.gd`: 155 checks passed: full 30-win schedule, existing retirement/Relics, empty markets, seller prices and invalid values, one-budget lifecycle, no double shop-entry/discount consumption, exact 10-gold spending, stable reloads, prior/current-run and tier restrictions, provenance, publication recovery and v9 reward migration.
- `test_marketplace_recovery.gd`: 27 checks passed: prepare/checkpoint/publication interruption, idempotent recovery, three-tier Seal merges, donor stats once, identical per-run pet IDs, stale sold backup prevention, corrupt independent records, price migration, balance compatibility, self-purchase toggle, maintenance, last active pet and invalid saved allowances.
- `test_marketplace_ui.gd`: 20 checks passed: empty/register/price/confirm/cancel/destination/shared-gold flow, five genuine historical offers, all Seal decisions, statistics, maintenance confirmation and release gate; screenshots inspected at 1280×720 and 1920×1080.
- Existing suites passed: Chaos 162; data 46; migration 160 battles with zero mismatches; scaling 114; Relics 215; local history 50; recovery 62; history integration 118 checks across 21 battles / 12 local encounters; scene UI 40; native shop input; full local-ghost battle playback; Chaos UI 4; Relic UI; history UI 20; game juice 29; music 24. Obsolete capture fixtures were updated to Relic-only reward flow, not removed gameplay coverage.
- Balance Editor server: 11 tests passed, including marketplace validation; localhost test access was authorized.
- Actual Godot MCP inspected the marketplace tree and ran an isolated five-listing scene using real registrations, checked an explicit runtime success property, captured its viewport and returned zero native errors/warnings. Screenshots and confirmation layouts were visually reviewed.

No exported release binary or multi-process stress test was produced. Optional SFX remain silent until assets are assigned, as before. Changes are not committed to Git.
