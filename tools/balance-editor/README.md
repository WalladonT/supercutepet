# Super Cute Pet Balance Studio

## Open the editor

Double-click `launch.cmd` in this folder, then open **http://127.0.0.1:8765** in your browser. Keep the console open; Ctrl+C stops the server. Requirements: Python 3.10+ and Godot 4.6.3. No npm, database, account, or cloud service is needed.

From the project root:

```powershell
python tools/balance-editor/server.py
```

If Godot moves, use `--godot "C:\path\Godot_console.exe"` or set `GODOT_EXE`. Use `--port 8766` if 8765 is occupied. The default executable matches this project's installed Godot on E:.

## Save and load changes

1. Edit fields, then leave the field to commit the edit to your draft. The header shows **Unsaved changes**. Numeric fields use normal keyboard entry.
2. Click **Validate** for field-specific errors and warnings.
3. Click **Save to project**. Godot validates the submitted snapshot before the server changes any files. Edits made while saving remain unsaved.
4. Restart the game, or choose **Reload data** in its development main menu. Reload never happens mid-battle. It discards the in-memory run, preserving the saved checkpoint for Continue.

Browser refresh keeps confirmed changes because they are in project JSON. An unsaved draft is also cached locally for the same disk revision. **Undo** remembers 40 draft edits; **Reload / discard** asks before discarding edits. If another editor changes the files, saving is blocked: export your draft, reload, and reconcile it.

**Validation → Restore last valid version** restores the configuration before the most recent successful save. The backup is `data/.backups/last-valid.json`. Restore also recovers broken JSON and an interrupted write if a valid backup exists. If no backup exists, fix the reported JSON file manually. Save cannot bypass an interrupted-write marker.

## Add a pet

Choose **Pets**, enter a unique lowercase ID such as `sleepy_otter`, and click **+ Add**, or select an existing pet and **Duplicate**. Set its display name, existing PNG sprite, ATK/HP, rarity, minimum shop level, appearance weight, and assigned abilities. Validate and save. It becomes eligible at its configured shop level on the next new roll after game reload.

Stable IDs cannot be renamed in the UI. Disable existing content instead of deleting it when saved teams may reference it. Disabled pets remain usable by existing saved teams but stop appearing in new shop rolls. Deletion is blocked for references in definitions and ghost presets; it cannot inspect every external saved team. Star previews are calculated from base stats, never stored separately.

## Add a Seal

Choose **Seals → + Add** or **Duplicate**. Choose tier I/II/III, price, appearance weight, an existing icon, and ability references. Default tier artwork is reusable; custom art is optional. The game still has one permanent slot per tier, three slots total. Disabled Seals remain loadable but no longer roll.

## Reuse effects and create abilities

Choose **Abilities → + Add**. Select a trigger, optional conditions (all must pass), and one or more effects. Configure targets and parameters, use arrows to order effects, and optionally set limits. **Use summary as description** generates a readable draft. Assign the ability to one or more pets/Seals. Editing a shared ability updates all its references.

For example: After Attack + Alive condition + Heal/self/amount 2/damage ratio 0, with per-exchange limit 1. This needs no GDScript. Shop stat effects use permanent duration; combat effects use battle duration. Invalid combinations are rejected, not silently corrected.

Supported effects: stat changes, damage, retaliation, healing, damage reduction, lethal-hit prevention, revive, healing amplification, interception, extra attacks, and shop gold. Copying abilities, stealing/removing arbitrary buffs, and arbitrary expressions are not implemented. They are not offered as supported effects.

To request a genuinely new effect, describe its timing, target, parameters, duration, limits and a concrete example. Implementation steps are documented in `data/README.md`: add an explicit GDScript handler, validation/registry metadata, and regression tests. The form then picks up its parameter schema automatically.

## Compare, balance, export

Check roster rows for comparisons. Search, sort and filter support larger rosters; Seals group by tier. **Shop** edits level counts, upgrade costs, discounts, category shares, rarity and tier distributions. Expand a probability preview for each level. Probabilities are per newly rolled offer, conditional on enabled eligible pools; frozen offers, later eligibility changes and sampling variation affect observed shops.

**Global Balance** edits run/economy/star/combat settings. Probability rows must total 100%; values are never silently normalized on save. Increase balance/ruleset versions when publishing intentional changes.

Export complete JSON, ability JSON, pet CSV or Seal CSV from roster screens. Canonical files remain authoritative. Export is a portable snapshot, not a second runtime data source; the MVP uses server saving rather than JSON import.

## Limits and compatibility

- Current layout supports 1–5 pets, 1–5 offers per level, and 1–3 stars. Additional shop levels are supported within schema limits. Larger formations need a layout change.
- Save versions 1–6 migrate to version 7. Existing IDs, frozen offer identities/prices, bonuses and progress are retained where compatible. Removing IDs, reducing available team/star/shop levels, changing Seal tiers or incompatible star thresholds can make a saved run unavailable. Restore the prior data to continue; the menu reports the incompatibility and does not overwrite the checkpoint.
- A disabled ability does not execute; a disabled pet or Seal still retains its other definitions for saved teams.
- Definitions load once, not each frame. Exported Godot builds must include `data/*.json` and `data/schemas/*.json` as non-resource files in the export preset. Development source launches already read them directly.
- Local server is loopback-only, checks Host/Origin and an editor token, and only writes under `data/`. Assets and editor static files are read-only. Keep it local; it is not a remotely hosted multiuser service.
- Registry and ghost documents are implementation-owned/read-only in the editor. Asset selection uses existing project PNGs; add new artwork under `assets/` separately and reload the editor.

## Verification

Automated regression suites live in `tests/`. `test_data_migration.gd` compares 160 saved pre-refactor battle cases (result, exchanges, attack order and final stats). `test_data_system.gd` covers edited definitions, new content, generic effects, saves and invalid input. `test_balance_server.py` uses an isolated `.qa` directory to exercise actual HTTP save/reload/restore, broken JSON recovery, invalid data, stale revisions, tokens/origins and path restrictions.

```powershell
python tests/test_balance_server.py
& 'E:\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe' --headless --path . --script res://tests/test_data_system.gd
```

Run Godot tests with APPDATA/LOCALAPPDATA redirected to the project's `.qa` folder so tests never use your real saved run. Visual tests `test_ui.gd` and `test_ui_polish.gd` require graphics (omit `--headless`).

## Configure star-based skills

In **Abilities**, each numerical effect parameter has **Multiply by Star Level**, **No Scaling**, or **Custom Values**. Custom mode exposes values for stars 1, 2 and 3. Changing a base value or scaling option updates the live preview after the field is committed. The preview calls Godot's actual resolver, including rounding rules; it requires the local server and a valid draft. Integer magnitudes reject fractional custom values. Percentages default to No Scaling and may explicitly opt into valid custom/multiplied values.

**Ability preview / new effect source** selects innate pet versus Seal context. Innate creation defaults eligible magnitudes to Multiply; Seal creation defaults to No Scaling. Existing missing metadata remains No Scaling. The source selector is a preview/creation aid, not a change to where an ability is equipped: execution ownership always comes from the pet or Seal reference. Seal execution stays unscaled even when sharing an innate definition.

The pet and Seal screens also show live three-star skill previews below their ability references. Pet tooltips in the game use the current pet's stars automatically; you do not write three descriptions. The editable description remains base/reference prose, while the live table and game tooltip derive effect text from the current configuration.

Migrated pets: Hamster, Penguin, Bunny, Duck, Turtle, Cat, Raccoon and Dragon. Turtle still blocks only its first hit, Raccoon still multiplies by equipped Seal count after applying the star coefficient, and Dragon retains its existing 1-point base splash. Relics are now implemented through the shared executor. Relic-source previews remain fixed across stars; copied abilities remain unsupported.


## Relic authoring

Use **Relics** for the 18 starting treasures, tier, weight, icon, tags, Roguelike/Arena mode availability and reusable ability assignments. Add and Duplicate create new stable IDs. Persisted Relics should be disabled; deletion is blocked for IDs already present in the loaded saved bundle, since runs may own them. Unsaved new definitions can be deleted. The ability builder exposes Relic counter scope (pet/team) and explicit innate repeat eligibility. Select Relic preview to see non-scaling runtime parameters. Existing per-battle limits reset per shop phase when used for shop hooks.

Use **Relic Rewards** for milestones, count limits, probabilities and guaranteed tiers. Each distribution must sum to 100%; the preview shows eligible pools and renormalized tier probabilities, with guarantees identified separately. Duplicate prevention remains enabled to preserve the core one-copy rule. Smaller/exhausted pools are supported and reported by validation. Item selection weight is edited in the roster.

Both new JSON documents participate in validation, atomic save, revision checks, backup/restore and export. The server continues to bind only to localhost. Reload game data at the main menu after saving; pending reward choices in an existing run do not reroll. Placeholder tier icons reuse the Seal artwork until dedicated Relic art is supplied.

## Chaos Run settings

See [Chaos Run](../../CHAOS_RUN.md) for the new Global Balance controls, battle-count Relic distributions, unlimited-star previews and save migration rules. These supersede the earlier fixed three-star and five-Relic progression.

## Local Pet Marketplace

Global Balance includes marketplace enablement, ordered victory milestones, offer and transaction limits, price bounds/default, and previous-run self-purchase. Maximum gold capacity is shown alongside these controls. Validation requires unique ascending positive milestones below the run limit and integer prices within capacity. Registration fee and increment are fixed at 0 and 1; reroll, resale, expiration, cross-tier/current-run purchase remain unsupported and must stay false. Free opponent pet reward settings were removed; opponent Relic spoils settings remain. Listing and transaction management is only in the debug in-game Marketplace History screen, never this editor.

Battle Spoils: `Global Balance → chaos → spoils → start_stage` defaults to 11 (after stage 10). Each eligible nonterminal battle offers up to three unique unowned enabled Roguelike Relics, sampled by definition weight from the full pool. Existing pending choices remain intact. Scheduled Relic rewards remain separate. A depleted pool offers fewer choices, or none if exhausted.

## Skill code and conditional recipes

Open Abilities and expand **Skill code · editable JSON / IF conditions**. Use either example, customize its trigger/conditions/effects, then **Validate & apply to draft**, followed by **Save to project**. The whole bundle is checked by Godot before code reaches the form. Invalid code or stale form changes leave the draft unchanged. Code buffers persist only within the current browser tab; apply before refreshing. Undo works after applying. IDs cannot be changed here.

`after_survive_damage` means take positive HP damage and survive; `after_damage` also fires on lethal damage; `after_ally_attack` means another living friend attacks. These existing engine events now have friendly dropdown names. Conditions are AND: `alive` plus `hp_below` with `ratio: 0.5` means alive AND below half HP. Example recipes grant 2 ATK to self, for this battle, at most once per exchange and three times per battle. Numerical scaling follows the selected effect-source defaults; inspect scaling metadata before saving. Multiple abilities express independent conditional branches, not mutually exclusive if/else. Arbitrary code, loops and unregistered mechanics are not executed. New mechanics still require explicit engine implementation.

## Pet classes and class Relics

In **Global Balance → Pet classes & team bonuses**, add a stable class ID, edit its name, enable/disable it, and add count/ATK/HP thresholds. In **Pets**, select one or more class checkboxes. The starter Mammal tiers are 2 pets → whole team +2 HP and 4 pets → whole team +4 HP (not +6), battle-only. Other starter tags are Flying, Bird and Reptile; these have no bonuses until configured.

For a class Relic, create/duplicate an ability with Battle Start, Modify Stat, target All Allies, and **Target class filter: Mammal**. Set its ATK/HP values and battle duration; assign the ability to the Relic. Use team scope and a once-per-battle limit when it should apply once to the team. Validate, save and reload game data. Existing Relics and skills are not automatically modified.

## Five pet rarities

Pets and filters support Common (green shadow), Rare (light blue), Epic (purple), Legendary (orange), and Mythical (red). Assign rarity in Pets; edit per-level probabilities in Shop. Defaults unlock Legendary at level 4 (3%) and Mythical at level 5 (2%); level 5 Epic/Legendary/Mythical weights are 32/6/2. These are conditional pet-rarity shares with nonempty eligible pools. Existing pets retain their rarities; assign new-tier pets to populate those pools. Empty Legendary/Mythical pools produce warnings and are excluded from runtime rolls.
