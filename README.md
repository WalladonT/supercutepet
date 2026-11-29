# Super Cute Pet

A complete small Godot 4 auto-battler using the eight supplied pet PNGs.

## Launch

Open `D:\Godot_Game\supercutepet\project.godot` in Godot 4.4.1 or newer and press F6/F5 from the main scene/project. The project main scene is already configured; F5 works immediately.

The original nested starter at `supercutepet/` is preserved. Open the project at the root above, not the nested starter. Godot may print an informational warning that it ignores the nested project.

Local command:

```powershell
& 'E:\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64.exe' --path 'D:\Godot_Game\supercutepet'
```

## Play

- Start with 10 gold, 3 hearts, 0 victories, and an empty team.
- Recruit costs 3 gold. Equip costs 3 gold and applies to the selected pet. Each pet has one tool and one accessory. Replacing an item destroys the old item.
- Hover equipment names in the party to read their effects.
- Arrows reorder pets. Slot 1 is the front; slot 3 is the back. Selling gives 1 gold and removes the pet's equipment.
- Reroll costs 1 gold. Start battle requires at least one pet.
- Battles play automatically; choose 1x, 2x or 4x. Speed changes apply to subsequent animation events.
- Victory adds one win. Defeat costs one heart. Draw changes neither. Every result advances the round.
- Pets recover fully and the next shop provides exactly 10 gold. Reach 10 wins to become Champion; zero hearts ends the run.
- Play a new run replaces the existing save. Continue restores the most recent safe point.

## Implementation

`scripts/core/catalog.gd` contains all eight pet definitions, eight equipment definitions, and six legal ghost parties. Ghosts progress from one unequipped pet to fully equipped trios based on win count. Their dictionary representation supports adding further parties without changing combat.

`scripts/core/run_state.gd` owns transactions, formation, progression, seeded shop RNG and validated JSON persistence. Seeds and RNG states are serialized as strings to preserve 64-bit precision. Saves use a temporary file and rename. Invalid/missing saves disable Continue without crashing.

`scripts/combat/combat.gd` clones persistent teams, runs deterministic simultaneous exchanges, and produces events with state snapshots. It has no dependence on frame timing or UI. Battle stats never leak into the saved team.

`scripts/pets/pet_actor.gd` is the shared Sprite2D/Tween animation controller: idle, squash/hop attack, hit shake/flash, ability pulse/sparkles, faint, and victory. Every animation resets its transforms; enemies mirror only their sprites.

`scripts/ui/game.gd` manages the menu, market, battle, result and run-end views within one main scene. This keeps the small MVP simple while separating data, simulation, state and presentation. The interface scales from 1280x720 to 1920x1080 using canvas stretch.

All supplied PNGs are unchanged, with their original transparency and proportions. SHA-256 comparisons verified identical source and destination files.

## Combat ordering

Formation arrays are front-to-back. Battle-start effects process player then enemy, front-to-back: Lucky Bell, Raccoon equipment count, then Penguin's friend-behind buff.

Both attack powers are captured before damage. Both primary damage instances apply before hurt triggers. Then player hurt, enemy hurt, player after-attack and enemy after-attack effects resolve. Faints and kill rewards follow, then surviving pets advance.

- Turtle and Tiny Shield stack and are consumed on the first incoming hit, even if completely blocked.
- Duck and Spiky Vest need positive damage and a surviving owner. Retaliation also triggers damage reactions; recursive retaliation terminates because HP decreases.
- A committed attack can still produce Dragon splash or Spoon healing if its attacker falls during the exchange. Stat growth applies only to living pets.
- Bunny chooses the first living friend deterministically. Cat must survive to receive its knockout growth.
- Healing cannot revive or exceed maximum HP. Chef Hat requires positive HP restoration.
- A battle still unresolved after 100 exchanges is a draw.

Results are committed and saved before visual playback. Closing the game mid-battle resumes at Results, so reopening cannot replay rewards or evade losses.

## Verification

Tested on the actual local Godot 4.4.1 executable and NVIDIA OpenGL renderer.

```powershell
$engine = 'E:\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe'
& $engine --headless --path 'D:\Godot_Game\supercutepet' --script res://tests/test_game.gd
& $engine --path 'D:\Godot_Game\supercutepet' --script res://tests/test_ui.gd
```

- Gameplay suite: 467 assertions, 0 failures, including 160 seeded valid-loadout battles.
- Rendered UI suite: 22 checks, 0 failures. Exercises actual button signals for shopping, equipment, arrangement, combat, results, next shop, save continuation and restart.
- Screenshots inspected at 1280x720 and 1920x1080. Wrapping, spacing and moving battle nameplates corrected during visual QA.
- Clean engine import and runtime. The preserved nested starter produces an expected scan warning, not a compile error.

The UI test temporarily saves a test run and restores any prior save afterward. Set `PET_QA_OUTPUT` to an existing directory to write screenshots.

## MVP limitations

Equipment uses simple letter-badge placeholder icons. There is no sound/music or exported standalone executable. Six preset ghosts replace online opponents, and balance has smoke/regression coverage rather than extensive player testing. Save format is version 1 with no migration from future formats. All art is your supplied single-image artwork, animated procedurally.
