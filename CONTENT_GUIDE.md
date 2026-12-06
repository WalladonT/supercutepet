# Adding content and saving your work

## Start Balance Studio

Double-click **Start Balance Studio.bat** in the project root. Once the console says the server is running, open http://127.0.0.1:8765 in your browser. Keep the console open; Ctrl+C stops it. Python 3.10+ and the installed Godot console executable are required. There is no npm installation step.

If port 8765 is already used, use the existing Studio window or run this in PowerShell:

```powershell
cd D:\Godot_Game\supercutepet
& '.\Start Balance Studio.bat' --port 8766
```

Then open http://127.0.0.1:8766. If Godot moves, supply `--godot 'C:\path\Godot_console.exe'`. The existing `tools/balance-editor/launch.cmd` also remains available.

## Add a character

1. Put a transparent PNG in `assets/pets/`, for example `sleepy_otter.png`. Leave existing pet art intact. Open Godot so it imports the asset, then reload Studio to refresh its asset list (save any draft first).
2. In **Pets**, enter a unique lowercase ID such as `sleepy_otter`, then **+ Add**. Alternatively duplicate a similar pet with a new ID.
3. Set the display name, sprite (`res://assets/pets/sleepy_otter.png`), base ATK/HP, rarity, minimum shop level, appearance weight, description, and enabled state.
4. Assign an ability from the ability list. A duplicated pet may reference the original pet's ability: duplicate that ability too if you want independent behavior.
5. Click **Validate**, fix errors, then **Save to project**.
6. Restart the game or use **Reload data** at the development main menu. A new shop roll must satisfy the pet's rarity and level requirements; existing offers will not change automatically. Verify its art, tooltip and skill in play.

Stable IDs are save references. Do not rename an existing ID to rename a character: edit its display name. Disable old content rather than deleting it. Runtime definitions are stored in `data/pets.json`; new pets do not need a separate character script or scene when they use the existing systems.

## Add a skill

In **Abilities**, add a new stable ID or duplicate a similar ability. A skill consists of **when it triggers**, **conditions**, **targets**, **effects**, and **limits**.

Example: an otter that heals itself after attacking:

- Trigger: After Attack.
- Condition: Alive (so a defeated pet does not attempt the effect).
- Effect: Heal; target: self; amount: 2; damage ratio: 0.
- Per-exchange limit: 1.
- Amount scaling: Multiply by Star Level for 2/4/6 healing at stars 1/2/3, or No Scaling for a fixed 2.

Use the generated summary as a description if useful, assign the skill to your pet in **Pets**, validate, save, reload and test it. Healing restores missing HP; it does not increase maximum HP or revive a defeated pet. Shared ability edits affect every pet/Seal/Relic referencing that ID. Seal and Relic effects do not scale with pet stars.

Existing effects can be combined without coding. A genuinely new mechanic needs implementation in `scripts/combat/effect_registry.gd`, matching registry/validator/trigger metadata, and tests. See `data/README.md` for the extension contract. Describe a new mechanic using timing, target, magnitude, duration, limits and a concrete battle example; text descriptions alone cannot implement it.

The current game has unlimited gameplay stars within technical bounds. Merges add copies and half the donor's permanent stats, rounded upward; they do not recalculate stats from a base-star multiplier. Some older sections of the data/editor documentation describe superseded progression rules; use `AGENTS.md` and `CHAOS_RUN.md` for current progression.

For data/ability work, run `tests/test_data_system.gd`, `tests/test_data_migration.gd`, affected gameplay suites, and `tests/test_star_scaling.gd` if scaling changed. Run tests with APPDATA/LOCALAPPDATA redirected to an isolated `.qa` profile, not your normal save profile. Validate alone is not a gameplay test.

## Commit and push with Git

A **commit** is a named local snapshot. A **push** copies committed snapshots to GitHub. Saving in Studio writes JSON files but does not commit or push them.

This project currently uses branch `main` and remote `origin` at https://github.com/WalladonT/supercutepet.git.

In PowerShell, review first:

```powershell
cd D:\Godot_Game\supercutepet
git branch --show-current
git status --short
git diff --stat
git diff -- data/pets.json data/abilities.json
```

For an example otter addition, stage only files you intentionally changed (substitute your real filenames):

```powershell
git add -- data/pets.json data/abilities.json assets/pets/sleepy_otter.png
git diff --cached --stat
git diff --cached
git commit -m "Add Sleepy Otter and its healing skill"
git push origin main
git status --short
```

Include any other intentionally edited data, scripts, scenes or tests. `git diff --cached` shows everything staged, including files staged earlier. This repository currently has changes from several development tasks, including tracked editor/cache files: avoid blindly using `git add .`. Stage the intended source changes after review. No commit was created by this guide.

To undo staging without losing your edits:

```powershell
git restore --staged -- path/to/file
```

To view recent saved snapshots: `git log --oneline -5`. If Git asks for your identity, set `git config user.name "Your Name"` and `git config user.email "your-email@example.com"` in this repository using your own identity. If push is rejected because GitHub has newer commits, fetch and review before merging; do not force-push as a routine fix.
