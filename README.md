# Super Cute Pet

A complete small Godot 4 auto-battler using the eight supplied pet PNGs.

## Launch

Open `D:\Godot_Game\supercutepet\project.godot` in Godot 4.6.3 or newer and press F6/F5 from the main scene/project. The project main scene is already configured; F5 works immediately.

The original nested starter at `supercutepet/` is preserved. Open the project at the root above, not the nested starter. Godot may print an informational warning that it ignores the nested project.

Local command:

```powershell
& 'E:\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64.exe' --path 'D:\Godot_Game\supercutepet'
```

## Play

- Start with 10 gold, 3 hearts, 0 victories, and an empty team.
- Recruit costs 3 gold. Seals cost 3 gold and attach permanently on drop without a confirmation dialog. Each pet has one slot per tier I/II/III, fillable in any order. There is no active equipment bag, removal, swapping, replacement, or transfer.
- Hover a pet or its Seal indicators for names and effects. Selecting a pet also exposes its Seal summary; hover that summary for full descriptions.
- Teams have five persistent slots. Slot 1 is front on the right and slot 5 is back on the left, matching battle; gaps are skipped in combat without changing the saved formation.
- Drag a pet onto a different type to swap, or onto an empty slot to move. A drag preview follows the pointer; soft green ground rings mark valid targets and gold rings mark merges. For touch/click input, choose Move, then the destination slot.
- Drag a pet offer into an empty slot to buy. Drag a matching offer onto a pet to buy and merge, even with a full team. Drag Seal offers onto pets to review and confirm a purchase. Canceling changes nothing. Every action validates gold and destination before charging.
- Drag matching one-star duplicates onto the pet you want to upgrade. The original pet plus two copies makes two stars (3 total). Add three more one-star copies to reach three stars (6 total). Two-star pets cannot be used as donors. Hover for progress; two-star pets show 0/3, 1/3 or 2/3 extra copies. Overfilled stacks are rejected without consuming anything.
- Star upgrades use `ceil(original base stat * pow(1.5, stars - 1))` for ATK and HP, then add permanent bonuses. Battle-only buffs never persist. An upgrade plays a bounce, gold sparkles and a “2 STARS!” or “3 STARS!” banner.
- The merge target stays in place and retains all nonconflicting Seals. For each conflicting tier, choose exactly one Seal; the others are consumed. The merge is atomic and cancellation preserves both original pets. Selling gives 1 gold and consumes the pet and its permanent Seals.
- Reroll costs 1 gold. Start battle requires at least one pet.
- Shop Level 1 starts with Common pets. Upgrade to Level 2 for 8 gold, then Level 3 for 14 gold. Each tier's price drops by 2 per subsequent round, to a minimum of 2. The next discount schedule starts at the round you bought the previous tier. Only one upgrade per shop phase. Capacity grows from 3 to 4 to 5 total offers. Each upgrade appends a free offer immediately, preserving every previous slot, including purchased holes. Newly generated offers use the new level.
- Freeze (snowflake) costs nothing. Unsold offers retain their exact identity and price through the next battle; purchased slots stay empty until the next shop fills them. Freeze resets after that transition. Unfreeze before manually rerolling; buying remains allowed while frozen.
- Rarity controls availability, never stats or ability strength. Common: Hamster, Penguin, Bunny, Duck. Rare: Cat, Raccoon. Epic: Turtle, Baby Dragon. Pet draws use Common/Rare/Epic proportions of 100/0/0, 70/30/0, and 50/35/15 by shop level. These percentages are conditional on a pet offer; the category split is 65% pets / 35% Seals. Within a rarity, each pet uses its appearance weight (currently equal). Empty or ineligible categories are removed before normalization.
- Seal tier weights apply only after selecting the Seal category: Level 1 = 100% I; Level 2 = 35% I / 65% II; Level 3 = 10% I / 25% II / 65% III. Lower tiers remain available. All shops, including the initial shop, use this generator.
- Battles play automatically; choose 1x, 2x or 4x. Speed changes apply to subsequent animation events.
- Victory adds one win. Defeat costs one heart. Draw changes neither. Every result advances the round.
- Pets recover fully and the next shop provides exactly 10 gold. Reach 10 wins to become Champion; zero hearts ends the run.
- Play a new run replaces the existing save. Continue restores the most recent safe point.

## Implementation

`scripts/core/catalog.gd` contains all eight pet definitions, legacy equipment definitions (migration only), and six legal ghost parties. `scripts/core/seals.gd` defines the 12 Seals, separate tier/category weights, slot validation and merge choices. Ghosts progress from one unequipped pet to five-pet teams with two-star units and a three-star front unit at eight or more wins. The actual battle passes the player’s shop level; locked species are replaced deterministically with eligible species. Ghosts use the same catalog stat calculations as the player. Their dictionary representation supports adding further parties without changing combat.

`scripts/core/run_state.gd` owns transactions, formation, progression, seeded shop RNG and validated JSON persistence. Seeds and RNG states are serialized as strings to preserve 64-bit precision. Saves use a temporary file and rename. Invalid/missing saves disable Continue without crashing. Version 5 saves retain formation, cumulative copy progress, stars, all three Seal slots, offer tiers/identities, capacity, freeze, discount state, RNG continuation and combat ruleset version. `team_snapshot()` exports pet IDs, species, formation, stars, copies, permanent bonuses, all Seal slots and their tiers, and combat ruleset version 2 for a future arena. No online PvP is implemented.

### Legacy migration

Versions 1–4 are validated before migration. The complete original JSON is retained under `legacy_archive.original_save` in future saves, including old equipped items, inventory and offers, so it can be extracted for rollback with the prior game version. Loading alone never rewrites the source file. Equipped/stored equipment is removed from active gameplay and refunded at 3 gold per item; no arbitrary Seals are assigned. The refund applies once when upgrading to v5. Unsold equipment offers become newly generated offers at no cost, pet offers and purchased holes remain, and additional unlocked slots are generated. Wins, hearts, gold plus refund, round, formation and star progress are preserved. Versions 1/2 default to Level 1 with a fresh discount schedule. Version 3 two-star copy counts convert to cumulative copies (two equivalent copies become six base copies and three stars). Existing three-star pets remain upgraded. To roll back, use a copy of the archived original save with the prior game; later Seal-era progress is not representable in the older format.

`scripts/combat/combat.gd` clones persistent teams, runs deterministic simultaneous exchanges, and produces events with state snapshots. It has no dependence on frame timing or UI. Battle stats never leak into the saved team.

`scripts/pets/pet_actor.gd` is the shared pet display and Sprite2D/Tween animation controller. Its separate sprite, centered stars, compact stat row, three small Seal indicators and grounding shadow are reused by shop, team and battle views. `scripts/ui/pet_stat_icon.gd` draws font-independent sword and heart icons. Selection uses a soft ground ring; hover/drop hints are drawn by `pet_drop_zone.gd`, without visible pet cards. Animations include: idle, squash/hop attack, hit shake/flash, ability pulse/sparkles, faint, and victory. Every animation resets its transforms; enemies mirror only their sprites.

`scripts/ui/game.gd` manages the menu, market, battle, result and run-end views within one main scene. This keeps the small MVP simple while separating data, simulation, state and presentation. Reusable `scripts/ui/pet_drop_zone.gd` Controls handle native drag previews and drop dispatch; all transaction and merge rules stay in run state. The interface scales from 1280x720 to 1920x1080 and smaller windows using aspect-preserving canvas stretch. Shop pets and Seals are purchased by dragging onto a team slot; prices remain visible without purchase buttons. Conflicting pet merges still require choosing which Seals to keep.

All supplied PNGs are unchanged, with their original transparency and proportions. SHA-256 comparisons verified identical source and destination files.

## Combat ordering

Formation arrays are front-to-back. Battle-start effects process player then enemy, front-to-back: Raccoon gains one ATK per equipped Seal, then Penguin buffs the friend behind.

Both primary attack powers and targets are committed before damage. Both damage instances apply, then player hurt, enemy hurt, player after-attack and enemy after-attack effects. Resolve faints, then player Echo and enemy Echo (each once), resolving faints after each bonus attack. Battle-only flags and buffs are reset by cloning the saved team.

- Rage/Berserker/Thorns require positive **attack** damage and a surviving wearer. Splash/retaliation cannot retrigger these Seals; Duck still reacts to all positive damage.
- Turtle blocks the first hit; Opening Guard blocks the first attack. These reductions stack. Effective damage excludes blocked damage and overkill.
- Recovery heals after each attack; Vampiric heals once per damaging attack, rounding 25% of effective damage upward. Healing Aura adds one per heal performed by the wearer. Healing is capped and never resurrects.
- Guardian intercepts once for the living ally directly behind it. Current normal attacks target the front, so Guardian is mainly preparation for future attacks that target rear allies; the interception path is tested directly. Splash is not an attack and is not intercepted.
- Echo is one extra attack at half current ATK rounded up, only if alive after the normal exchange. It can trigger other attack effects, but cannot repeat itself.
- Rebirth restores 40% max HP rounded up before final faint/knockout rewards. Final Bunny/Cat faint/KO effects occur only when revival is exhausted. Last Stand prevents one lethal hit, including secondary damage.
- Dragon and Chain Lightning resolve sequentially; Chain Lightning picks the next living rear enemy if Dragon defeats the first rear target. A committed attack retains splash if its attacker falls; dead wearers cannot heal.
- All Seal values are initial balance defaults. A battle unresolved after 100 exchanges is a draw.

Results are committed and saved before visual playback. Closing the game mid-battle resumes at Results, so reopening cannot replay rewards or evade losses.

## Verification

Use Godot 4.6.3. The suites cover the existing abilities and Seals, five-pet battles, front replacement, transactional purchases, star scaling, atomic Seal choices, old-save migration, deterministic combat and the complete shop → battle → results loop.

```powershell
$engine = 'E:\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe'
# Isolate test user data from the player's real run save.
New-Item -ItemType Directory -Force '.qa' | Out-Null
$env:APPDATA = Join-Path (Get-Location) '.qa'
$env:LOCALAPPDATA = Join-Path (Get-Location) '.qa'
$env:PET_QA_OUTPUT = (Resolve-Path '.qa').Path
& $engine --headless --path . --script res://tests/test_game.gd
& $engine --headless --path . --script res://tests/test_team_upgrades.gd
& $engine --headless --path . --script res://tests/test_shop_progression.gd
& $engine --headless --path . --script res://tests/test_seals.gd
& $engine --path . --script res://tests/test_ui.gd
```

The UI suite injects actual mouse press/move/release events through Godot's viewport, verifies native drag activation, and tests offer purchases, swaps, moves, merges, invalid drops and insufficient gold. It also exercises button actions and save continuation, and writes screenshots at 1280x720, 1920x1080 and 960x540. It restores any pre-existing test save on normal completion. `.qa/` is ignored by Git.

Latest local verification on Godot 4.6.3:

- Gameplay regression suite: 499 checks, 0 failures (including 160 seeded five-versus-five battles).
- Upgrade/persistence suite: 42 checks, 0 failures.
- Shop progression suite: 96 checks, 0 failures, including 36,000 seeded rarity draws, discounts, freeze transitions, six-copy merging and v2/v3 migration.
- Seal suite: 98 checks, 0 failures, including 60,000 seeded category/tier draws, all 12 effects, permanent attachments, atomic merges, refunds and snapshots.
- Graphical UI suite: 72 checks, 0 failures, using the NVIDIA OpenGL renderer.
- Shop, battle, native drag preview and merge highlighting captures were inspected; layouts were checked at 1280x720, 1920x1080 and 960x540.
- Editor import/validation exited successfully without GDScript compile failures. Editor startup still printed `Unexpected NUL character` diagnostics; the existing MCP debugger script contains a `\u0000` escape. The addon was not modified. Runtime suites emitted no script errors.
- During the shop progression pass, MCP status reported `editorConnected: false`; scene inspection and viewport capture returned `EDITOR_NOT_CONNECTED`. Validation and captures therefore used the isolated Godot CLI runtime. The real player save was not modified.

## MVP limitations

Seals use the supplied triangular PNGs: blank, gray, light blue and gold. There is no sound/music or exported standalone executable. Six preset ghosts replace online opponents; balance has regression coverage rather than extensive player testing. Three stars is the cap; stacks exceeding the next upgrade threshold are rejected safely. Rarity weights and late three-star ghosts have regression coverage, but still need longer balance playtesting. Original pet PNGs remain unchanged and use procedural animation. Future save versions are rejected rather than guessed.

## Minimal presentation pass

The shop and team no longer use individual pet card backgrounds. Pets stand on subtle shadows, with centered gold stars and short sword/heart stat rows. Seal offers use small pastel tokens; pet abilities and copy progress remain in tooltips. Team selection uses a green ground ring, valid drops use soft highlights, and duplicate targets show a gold merge glow and hover hint. Move/Inspect/Sell controls appear only when a pet is selected. Battle uses a single soft field with no individual pet panels and keeps live stats, Seals, name labels and frontline guidance.

Visual review covered shop, empty slots, selection, drag preview/merge highlighting, upgrade feedback and battle at 1280x720 and 1920x1080, plus the 960x540 shop. Interaction coverage is automated native mouse input; no manual play-through is claimed. Seals use the supplied triangle artwork, and touch hardware was not tested.


## Hover and triangle UI polish

The four original PNGs from `supercutepet_seals_v2.zip` are preserved in `assets/seals/`. `seal_socket.gd` and `seal_widget.gd` render three 32-pixel triangular sockets below team and battle pets: blank for empty, gray for Tier I, light blue for Tier II, gold for Tier III. Shop Seals reuse the same artwork at a larger size. Shop pet previews omit empty sockets to reduce clutter.

`star_progress.gd` draws completed gold stars and one gray star when copies exceed the current star threshold: one star with 2 copies, or two stars with 4 or 5 copies. Three stars never display a gray star. Exact progress is in the star tooltip; progression rules and saves are unchanged.

`hover_info.gd` builds shared compact tooltip panels and consistent pet/offer/Seal content. Pet details include rarity, progress, base/current stats, ability names/effects and all Seals. Offers include cost and merge relevance. Individual sockets expose their tier, status and effect. Godot positions the native tooltips within the viewport; screenshots cover right-edge pet/offer hovers and lower Seal hovers. Battle hover regions follow moving pets and update current stats. Selected pets have contextual Move/Inspect/Sell controls for mouse or touch; Inspect opens persistent details. Action messages fade after four seconds.

Always-visible rarity labels, tier text, instructions, pet names, selected labels, empty-spot labels, long Seal summaries and shop discount explanations were removed from the market. Upgrade rules remain in its hover text. The battle retains transient event text instead of an accumulating log and removes nameplates and explanatory footer.

Validation: `tests/test_ui_polish.gd` adds 48 checks for star thresholds, slots, tooltip content and reduced clutter, with actual hover screenshots at 1280x720 and 1920x1080. The other five suites still total 807 passing checks. No combat/shop/save behavior was changed in this pass. MCP editor connection and scene inspection succeeded; its 2D capture is blank because this scene builds its UI at runtime. Runtime launch/capture/diagnostics returned `RUNTIME_ALREADY_RUNNING`, `RUNTIME_NOT_CONNECTED`, and `NO_RUNTIME_HISTORY`, respectively. Graphical test runs therefore supply the visual evidence. Existing addon NUL-character editor diagnostics remain; runtime tests emitted no script errors.

## Data-driven balance editor

Open tools/balance-editor/launch.cmd and visit http://127.0.0.1:8765. See [Balance Studio guide](tools/balance-editor/README.md) for content editing, saving, recovery and tests; [data architecture](data/README.md) documents runtime integration and new effects.


## Battle and UI presentation

Shared styling lives in `assets/ui/pastel_theme.tres` and `scripts/ui/ui_style.gd`.
`round_button.gd` supplies 48-pixel icon actions with hover/press feedback, focus,
disabled and toggle states. Supplied HUD/button artwork is preserved in `assets/ui`;
the banner shader masks black corners without altering the source images.

`feedback_layer.gd` pools 48 floating labels and derives numbers from consecutive
combat snapshots, separating HP buffs from healing. Combat activation records expose
innate/Seal/Relic identity for generic presentation; these records never feed back
into simulation. `pet_actor.gd` owns procedural animation and bounded sparkles.
Speed controls provide 1x/2x/4x playback; the bottom-right arrow skips to the already
committed result. The sound toggle mutes music and optional effects.

`game_music.gd.cue(kind)` provides rate-limited SFX hooks. The supplied three music
tracks remain connected; individual SFX are intentionally silent until streams are
registered in `sounds`. No additional sounds are synthesized or downloaded.

Visual regression coverage: `tests/test_battle_polish.gd`, `tests/test_ui_polish.gd`,
`tests/test_ui.gd`, `tests/test_relic_ui.gd`, and `tests/test_music.gd`. Run graphical
suites without `--headless`, with `PET_QA_OUTPUT` pointing to a screenshot directory.
Use isolated APPDATA/LOCALAPPDATA directories when testing to protect player saves.
