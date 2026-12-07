# Canonical game data and ability contracts

Runtime balance definitions live here. `pets`, `seals`, `abilities`, `balance` and `shop` are designer-editable; `ghosts`, `triggers` and `effects` are implementation-owned registries/presets. Every document has `schema_version: 1`. JSON schemas are in `schemas/`; GDScript adds cross-reference, asset, phase and probability validation. Do not duplicate runtime definitions in GDScript.

`GameData` parses once, validates before installation, caches compiled ID tables, and keeps canonical documents separate from derived descriptions and combat instances. Invalid startup data shows the error screen. Invalid reload retains the old cache but blocks gameplay until repaired. Files are replaced atomically with a transaction marker; the game refuses to reload a partial transaction.

## Ability execution

An ability has a stable ID, enabled flag, trigger, ordered AND conditions, ordered effects, limits and priority. Lower priority executes first. Equal priority preserves source order: pet references, then tier I/II/III Seal references. A shared ability ID executes once per ownership category (innate or Seal); cross-category references execute independently. Limits are keyed by pet UID and ability ID. A no-op does not consume the limit. Counts are reserved before effects to bound recursion. Battle/phase and exchange/round limits reset at their respective boundaries; shop activation counters are ephemeral across application restarts.

Combat operates on cloned pet instances; battle changes never mutate saved team bonuses. Shop stat effects add permanent bonuses. Star scaling is ceil(base stat * configured multiplier), then permanent bonuses. No expression evaluation or script paths are accepted from data.

## Timing and payloads

The editor's Triggers / Effects page reads `triggers.json`: each row describes timing, phase, actual payload keys, allowed effects and whether it modifies a pending event. Owner is a separate argument; exchange comes from the host. Missing context selectors resolve to no target; conditions needing missing context fail. Use the documented payload, not a guessed key.

- Battle start: team 0 front-to-back, then team 1; settle resulting faint chains before normal exchanges.
- Before attack: both front pets run hooks, then settle new faints. Surviving attackers commit normal powers and targets. Both normal hits apply before hurt/after-attack reactions, preserving simultaneous damage.
- Before receive attack runs even if damage will be fully blocked, including the living ally directly ahead that may intercept. It is distinct from before damage and positive-damage hooks.
- Before damage may adjust amount/blocking. After damage and after deal damage require positive effective damage; survivor hooks require positive remaining HP.
- After attack runs for a committed attack even if its actor fell; use Alive when required. After ally attack visits other living allies. Normal faints settle, then after_attack_resolved permits bounded extra attacks. Bonus attacks do not emit after_attack_resolved.
- Before heal runs on the healer and may adjust the amount. After heal/ally heal occur only for actual positive HP restored. Healing never revives; revive is a separate before-faint effect.
- Before faint can revive. Otherwise finalize faint, dispatch living opponents' after-enemy-faint, owner's on-faint, then living friends' after-ally-faint. Nested damage joins the pending queue in order. After revive runs only after successful revival.
- Battle end and outcome hooks notify both teams; victory/defeat are relative to each owner. Outcome is already decided, so these hooks do not change the reported result.
- Shop enter/leave/level-up visit occupied pets in formation order. Purchase/sale/merge/star-up/equip notify the affected pet. Mutations/payment happen before notifications. Sold pets are no longer in the formation. Limits use shop phase/round for the same executor fields.

Trigger depth and total activation guards abort runaway dispatch with a diagnostic. Designers should use bounded limits for recursive chains. Extra attack, revive, interception and lethal prevention require a finite battle limit. Guards are error containment, not a balancing mechanic.

## Extend the vocabulary

1. Define precise timing and expected behavior with a regression example.
2. Add a new explicit handler to `scripts/combat/effect_registry.gd` (or a condition in `ability_executor.gd`). Keep it deterministic and operate on host state, never eval editable strings.
3. Add its ID to the validator allowlist and its parameter types/ranges/defaults, valid targets, phases and description to `effects.json`. Update compatible trigger effect lists in `triggers.json`. Existing generic effects can be reused immediately.
4. For a new trigger, add an explicit dispatch site and `trigger_registry.gd` ID plus metadata. Never emit aliases for the same event.
5. Add tests for ordering, boundary conditions, no-target behavior, limits, persistence and interaction with existing abilities. Run existing migration and gameplay suites.
6. Reload the editor/game. Registry-driven controls automatically expose the new definition; bump versions for intentional published ruleset changes.

Unsupported effects such as buff stealing or ability copying remain unregistered until implemented and tested. The old Catalog.ITEMS table exists solely to validate/archive/refund legacy save equipment; it is not current shop content.

## Innate star scaling (balance 2 / combat ruleset 3)

Base stats remain ceil(original base * 1.5^(stars-1)), with multipliers 1/1.5/2.25. Permanent bonuses are added afterward. Skill magnitudes use the caster's stars (1/2/3), never the target's. Derived effect values are not persisted; save version 7 retains the existing star/copy representation.

`ability_scaling.gd` resolves a fresh effect copy for every execution. Optional per-parameter metadata:

```json
"scaling": {
  "attack": {"mode": "multiply"},
  "health": {"mode": "custom", "values": {"1": 1, "2": 3, "3": 5}}
}
```

Modes are `multiply`, `none`, and `custom`. Missing metadata means `none` for legacy compatibility. Custom values are required at all three stars and must satisfy the registered parameter's type and bounds. Integer magnitudes stay integers; percentages retain fractional values and existing effect rounding (for example ceil for damage-based healing and revive HP). Validation checks all three resolved values, including bounded percentages. No condition, activation limit, count, duration, timing, target selector, cost or boolean is automatically multiplied.

Execution ownership comes from the attachment: pet ability references are innate; Seal references are Seal-owned. Seal execution ignores star-scaling metadata, even for a definition shared with a pet. Duplicate references within the same ownership category execute once; an innate and Seal reference to the same definition execute independently, each with its own activation limits. Base definitions are never replaced by scaled values, so repeated triggers do not compound scaling.

Migrated innate magnitudes at stars 1/2/3:

| Pet | Effect |
|---|---|
| Hamster | +1/+2/+3 ATK after attack |
| Penguin | +1/+1, +2/+2, +3/+3 to ally behind |
| Bunny | +2/+4/+6 ATK to front ally on faint |
| Duck | +1/+2/+3 ATK after surviving damage |
| Turtle | Block 2/4/6 on first hit; still once |
| Cat | +1/+1, +2/+2, +3/+3 after its kill |
| Raccoon | +1/+2/+3 ATK per equipped Seal at battle start |
| Dragon | 1/2/3 splash damage; original base damage stays 1 |

All Seal magnitudes, percentages and activation limits remain unchanged. The scaling helper rejects star scaling for any non-innate source, including the `relic` source. Relics now use this shared resolver, with fixed magnitudes; Chaos Crown is a registered seeded random team effect. Copied abilities, summoning, buff stealing and debuffs remain unsupported. If copying is added later, its invocation must retain the original owner's source and star context and resolve the original base effect exactly once; it must not pass an already-resolved effect back through scaling.

The editor's `/api/preview` runs the same GDScript resolver and description generator as runtime, with the same JSON normalization and validation. It does not implement a competing JavaScript scaling formula. Tooltips derive current magnitudes dynamically. New eligible effect parameters default to multiply for innate creation via `innate_scaling_default` registry metadata; percentages and exceptional parameters default to none. Seal creation defaults to none.

`test_star_scaling.gd` exercises every current pet at all three stars, caster/target ownership, repeated activation, multiple parameters, custom/none/legacy modes, healing and retaliation, percentages, once-only revive/extra attack, Seal isolation, shared definitions, invalid metadata, save/load and descriptions. `test_data_migration.gd` explicitly removes scaling metadata to test the 160 pre-scaling fixture battles; it does not assert that deliberately stronger upgraded pets have unchanged battle results. `test_star_scaling_ui.gd` launches the game and captures scaled tooltips at 720p and 1080p.


## Relics (save v7, combat ruleset 4)

`relics.json` defines 18 stable IDs, icons, tiers, weights, mode compatibility and ability references. `relic_rewards.json` defines milestones, maximum owned count, choice count, tier distributions and guarantees. Duplicate prevention is a validated invariant (`true`), not a way to invalidate existing run identities. A disabled Relic stops appearing in new rewards; its saved ID remains valid.

Reward generation consumes the run RNG once per roll. Choices are unique and exclude owned Relics. Available tier weights renormalize; when all remaining weights are zero, remaining tiers receive equal weight. All choices roll independently from their eligible pools, then a configured guarantee replaces one random choice only if its tier is absent and eligible. Item weights apply within tiers. Small pools offer fewer choices; empty pools and a full collection mark the milestone resolved. Pending choices are saved exactly and must be resolved before the next shop. Pending rewards retain their original eligibility across balance reloads (up to the hard five-Relic cap).

The existing AbilityExecutor collects innate, Seal and Relic references, orders them by priority, and keeps counters by source/Relic/side and either pet UID or team scope. Explicit event IDs prevent replay of the same activation. Shop executor counters are persisted and reset on entering a new shop; battle executors and boon state are fresh each simulation. Relics never use star scaling. Echo Clock invokes only explicitly repeatable innate battle-start definitions, resolves original parameters with the caster's stars once, and never collects Seal or Relic references during the repeat.

Cost quotes execute `quote_cost` on an isolated executor copy. Successful transactions alone commit matching counters, before returning control to the UI. Coupon reductions precede free-price modifiers; both consume on the same successful Seal purchase and prices clamp to zero. Quote tools explain each applicable discount. Shop upgrades bypass this pipeline. Training Book runs on the recruited instance before merging; permanent bonuses transfer once and remain outside star multipliers. Selling and star-up hooks run after successful atomic actions.

`before_receive_heal` runs on the recipient after healer-side `before_heal`, only consuming the Fountain when positive healing can restore HP. Guardian Angel runs after ordinary damage reductions (priority 1000), only for attack damage, with one team-wide counter. `behind_position` scans the original formation after the fainted pet, skipping dead pets. Bonus attacks do not emit `after_attack_resolved`, preventing recursive Echo/Double Strike chains. Chaos Crown draws one shared boon from the battle RNG and announces it in the combat log. Its healing branch uses a separate once-per-pet registered ability.

Save v7 adds owned IDs, claimed/pending milestones, exact choices, shop counters and event sequence, plus Relic configuration version. Versions 1–6 retain their previous migration and initialize empty Relics. Snapshots include Arena-compatible combat Relic IDs and configuration version alongside formation, stars and Seals. Pass `relics: [left_ids, right_ids]`, `seed`, `round` and optionally `mode: "arena"` to `simulate`; economy hooks are never dispatched during battle. No matchmaking is included.

Run `tests/test_relics.gd`, `tests/test_relic_ui.gd` (graphical), data/scaling/migration suites and the balance-server tests after changing these systems. Legacy shop regression fixtures explicitly install the original three-level configuration in memory; canonical designer data (currently five levels) is not overwritten.

Reward selection uses `claim_relic` to persist ownership before advancing. A failed checkpoint restores ownership, claimed milestones and the exact pending choices without consuming RNG. The selection screen stays open with an error so the player can retry; Save & menu also stays on the screen if writing fails.

## Pet classes

`balance.pet_classes` owns stable class IDs, names, enabled flags and count/attack/health thresholds. Pet definitions have optional `classes` arrays (missing means none). Active pets count once per class, including repeated species; reserves do not count. Only the highest qualifying threshold per class applies; different classes stack. Before innate/Relic battle-start dispatch, each side receives its class bonuses once via the shared modify_stat effect. Bonuses are fixed, battle-only and never enter saves. Current compatible definitions determine classes for historical ghosts. Disable class IDs rather than deleting referenced ones.

Effects modify_stat/heal/deal_damage/retaliate support optional `target_class`: select normal targets first, then retain only members of that enabled class. This works for innate, Seal and Relic effects; original source scaling rules still apply. Missing/empty filter means all classes. No new Relic is granted automatically.
