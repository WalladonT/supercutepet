# Editing Super Cute Pet UI

Open a scene below in Godot's **2D** workspace. Move nodes with the editor or change their Layout, Transform, Theme Overrides and texture resources in the Inspector. Save, then use **F5 for the complete game**. Screen scenes are layout templates; use the 2D editor for their previews rather than F6 for standalone gameplay. The game entry remains `scenes/main_menu.tscn`; it loads the authored screen scenes without rebuilding their layouts.

## Screen map

| Scene under `scenes/screens/` | What to edit |
| --- | --- |
| `main_menu.tscn` | Heading, menu buttons, decorative pets and backdrop |
| `shop_screen.tscn` | Shop banner/buttons, centered offers, five `Active` slots, three `Reserve` slots, notices |
| `battle_screen.tscn` | Five `Friend` and five `Enemy` anchors, speed buttons, log and results control |
| `relic_selection.tscn` | Reward headings and centered card container |
| `battle_result.tscn` | Victory/defeat/draw summary and next action |
| `run_result.tscn` | Final roster, run statistics and replay controls |
| `battle_spoils.tscn` | Opponent Relic reward cards and navigation; no pet captures |
| `marketplace.tscn` | Historical pet offers, registration and next-shop budget |
| `marketplace_history.tscn` | Debug-only statistics and confirmed maintenance |
| `retirement.tscn` | Continue/retire choices |
| `data_error.tscn` | Data validation error presentation |

The existing game has a sound toggle, not a separate settings screen. Its button is in the shared resource bar; this migration does not add a new settings flow.

The design canvas remains 1280×720 with Godot's `canvas_items` stretch. Backgrounds fill the screen. Check 1280×720, 1920×1080 and 1600×900 after changes. Other aspect ratios may need additional authored layout work; this is not a new mobile layout.

## Shared components

- `pet_display.tscn`: `Motion/Portrait`, `Stats`, `Stars`, `Seals`, `Inspect` hover area and `Selection` shadow/highlight. Edit `Portrait` transforms for persistent artwork placement. `Motion` is reserved for procedural animation. The exported `portrait_override` can intentionally replace a data-bound portrait; normally pet texture comes from canonical pet data. `idle_animation` controls idle motion.
- `stat_display.tscn`, `star_indicator.tscn`, `seal_widget.tscn`, `seal_socket.tscn`: stat icons/numbers, gold and gray stars, three triangular sockets. Labels/icons are real nodes. Stars use an HBox; keep gold-star text wrapping disabled.
- `pet_slot.tscn`, `reserve_slot.tscn`: formation/drop targets and the shared pet display. Keep the drop target aligned with the artwork when moving children.
- `shop_offer.tscn`: shared pet display, Seal art, freeze marker and drag target. Edit its minimum size to change offer width. Edit `OffersCenter/Offers` separation/alignment in the shop scene to change spacing. Its CenterContainer centers 3, 4 or 5 live offers; purchased holes remain intentional spaces.
- `relic_card.tscn`, `relic_icon.tscn`, `relic_row.tscn`: reward cards and owned collection. Relic count is not capped. Scheduled reward button colors use the card's exported tier palette.
- `resource_bar.tscn`: title, sound toggle, round, wins, hearts and gold. Editing this updates all screens. `round_button.tscn` contains editable `Artwork`, `Glyph` and `ActiveBadge` children; its exported artwork/glyph select content.
- `tooltip.tscn`: reusable hover panel. Edit its style, text font, minimum width and wrapping here.
- `info_dialog.tscn`, `confirmation.tscn`, `seal_conflict.tscn`, `seal_choice.tscn`, `details_text.tscn`: dialog shells and variable rows. Popup calls honor the scene's authored size.
- `hanging_drag_preview.tscn`, `feedback_text.tscn`: drag suspension artwork and pooled floating feedback. Drag portrait scaling/position is intentionally calculated from visible texture bounds to keep the head/top attached to the cursor.

Open a component directly to change every use. To change only one instance, right-click it and enable **Editable Children**, then override the needed child property. Godot Containers control child positions and sizes: edit their separation, alignment, size flags and minimum sizes instead of dragging their children. Do not rename binding nodes without updating their GDScript references.

## Runtime ownership and previews

Screens contain representative serialized pets, numbers, stars, Seals and reward cards. They require no gameplay initialization in the editor. Small `@tool` scripts only draw icons, button content and ground highlights; they do not read/write saves or simulate combat.

`editable_screen.gd` removes children marked `metadata/preview_only` at runtime, then the controller fills containers from real game data. Nodes marked `metadata/binding` are shown only when the relevant screen state uses them. A preview's sample text, species, equipped Seals and stars are replaced by runtime values. Empty/occupied, selection, disabled/frozen state, tooltip contents, tier colors and animation are also dynamic. Authored coordinates, size, anchors and font overrides are not reset by binding. Pet sprite mirroring follows battle side; battle advance tweens move between the authored formation anchors.

`scripts/ui/game.gd` handles screen transitions, signals and existing game actions. It instantiates PackedScenes only for variable shop offers, reward cards, Relic icons/rows, conflict choices, dialogs and transient sold-pet feedback. `feedback_layer.gd` uses a bounded pool of the authored feedback component; procedural particle geometry remains animation code. No runtime scene generator exists. The optional controller `screen_overrides` map accepts alternate PackedScenes for a screen, including layout experiments and verification.

The shared theme is `assets/ui/pastel_theme.tres`. Component and screen overrides take precedence, so edit those when adjusting a particular element. Background textures are authored in each screen. Species/Seal/Relic content remains in `data/*.json` and the HTML balance editor; this refactor does not change balance, save schema or combat rules.

## Verification

Use the Godot console executable with `--path . --script res://tests/test_scene_ui.gd` (graphical, no `--headless`). Set `APPDATA`, `LOCALAPPDATA` and `PET_QA_OUTPUT` to the project's `.qa` directory first to isolate test saves and screenshots.

- `test_scene_ui.gd`: loads all ten screens, renders previews without gameplay scripts, saves/reloads an edited scene, verifies position/size/font/texture survival across refreshes, checks pet data binding, hover panels, centered 3/4/5 offers and three resolutions.
- `test_scene_shop_input.gd`: native pet/Seal drag purchases, no Seal confirmation, freeze/unfreeze, reroll, upgrade and sell callbacks.
- `test_scene_battle_ui.gd`: native hover tooltip, full battle playback, victory/results transition and save reload.
- `test_hanging_drag.gd`, `test_chaos_interactions.gd`, `test_chaos_ui.gd`, `test_relic_ui.gd`: existing interaction/visual regression checks. Relic UI fixtures now use current Chaos reward ordering.

The migration was also checked through Godot MCP: all ten scenes opened in the editor, the shop's real node tree and 2D viewport were inspected, and the main game launched and was captured with zero runtime errors/warnings reported. Core Chaos, Relic, scaling, data and migration suites were run separately; a runtime health check alone is not a gameplay test.


## History screens

`run_history.tscn` and `ghost_history.tscn` own the normal completed-run browser and development-only ghost browser. Their scripts bind dynamic records without resetting authored geometry. Shared history entries, statistics rows and pet/detail previews live in `scenes/components/`; `assets/ui/history_theme.tres` is scoped to these new screens. See `scripts/history/README.md` for node contracts, release gating and persistence. Do not run history transactions in editor preview scripts.
