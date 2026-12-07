# Game juice and presentation

## Tuning in Godot

Open `resources/presentation/game_juice_config.tres` in the Inspector. It controls idle bounce/breathing/rotation/period, attack anticipation/lunge/impact/recovery and distance, recoil, flash and floating-text duration, merge/star-up/shop timings, particle intensity, heavy-hit HP fraction, impact shake, live-effect limit, SFX streams, pitch variation and sound cooldown.

`scenes/vfx/*.tscn` exposes particle texture, tint, count, lifetime, direction, spread, velocity, gravity and scale. Static UI remains in editable scenes. Edit `Motion/Portrait` for persistent pet art transforms; runtime motion restores the authored Motion transform and leaves stats, stars and Seals stationary. Existing authored materials are not replaced.

Main menu **Sound & motion** stores presentation preferences separately in `user://presentation.cfg`: reduced motion, local impact shake, effects intensity, music/SFX volume and mute. Battle 1x/2x/4x and skip remain presentation controls; no global time scale is used. Reduced motion suppresses travel, recoil, flashes and shake and reduces particles. Intensity zero disables particles and feedback flashes/glows, retaining important text.

Main menu **Game Juice Lab** is gated by the actual debug build and the development flag. It previews the same pet, floating-text, VFX and audio components with all pet sprites and three speeds. Its sample numbers are demonstration values, not transactions. It never saves runs or publishes history/statistics. The reduced-motion preview changes the current session setting without saving it.

## Architecture and behavior

Combat is calculated and finalized before playback. `combat_presentation.gd` consumes snapshots and maps actual deltas to floating text and reaction priority. Heavy hits use damage / previous maximum HP. Combat emits only extra presentation metadata (`ability_id`, actual blocked amount and whether the whole hit was blocked); calculations, event order and combat RNG remain unchanged. Optional `presentation_effect_id` is a schema-enumerated category, never executable code.

Registered categories: attack_buff, health_buff, healing, direct_damage, shield, debuff, retaliation, summoning, revival, copy, repeat. Existing effects use sensible defaults. Summoning/copy categories provide visuals for future compatible effects; this update adds no new summon/copy gameplay mechanics.

Pet states include breathing/bounce, hover/selected, anticipation/lunge/recovery, damage/heavy damage, healing/buff/debuff/ability, faint/revive, merge/upgrade/recruit/sell, victory and defeat. New animation replaces previous motion/shader tweens and restores authored transforms. Drag previews retain the head hook and spring sway, with a larger portrait and soft shadow; invalid drops return a transient image to the source. Drop validity comes from existing gameplay validators.

Shop transactions save immediately. Feedback uses before/after snapshots: purchase travel, gold pulse/coins, sell fade, outgoing reroll images and staggered arrivals, frost bursts, upgrade sparkle, Seal travel to the correct tier, donor travel and actual merge deltas. Gray-progress and completed-gold stars receive distinct feedback. Relics pulse their HUD and synchronize team highlighting. No presentation callback buys, merges, damages or grants rewards.

## VFX and shaders

Reusable bursts: impact_burst, sparkle_burst, healing_hearts, buff_particles, debuff_particles, faint_puff, revival_glow, star_upgrade, seal_equip, freeze_effect, coin_burst, victory_confetti. Also floating_combat_text and flying_item scenes. Four small SVG particle textures are shared. CPU particles use decorative randomness independent of combat RNG; the audio manager has its own RandomNumberGenerator.

`assets/shaders/pet_feedback.gdshader` combines white damage flash, colored healing/upgrade/shield glow and defeat desaturation while preserving alpha. It does not alter source images. Frost and gold emphasis also use particles; no expensive full-screen effect or outline shader is installed. Impact shake is localized to the portrait so the UI remains stable.

Floating text uses 48 reusable labels, lane offsets, readable outlines and larger heavy-hit text. Particle bursts expire and are globally capped at 24 by default, with fewer particles at high speeds. No particle pool was introduced without evidence of a bottleneck; transient feedback is short-lived. This is not a full performance benchmark across hardware.

## Audio assets

The three supplied MP3 files remain the shop, battle and nonlooping victory tracks. One music player prevents overlap. Eight SFX voices use Music/SFX/UI buses routed to Master; duplicate events are throttled, with subtle decorative pitch variation.

Assign optional AudioStreams in the config's **Sounds** dictionary. All 21 currently have no sound asset and safely skip playback:

`hover`, `click`, `purchase`, `sell`, `reroll`, `freeze`, `merge`, `upgrade`, `seal`, `relic`, `attack`, `hit`, `heavy_hit`, `heal`, `buff`, `debuff`, `block`, `faint`, `revive`, `victory`, `defeat`.

Short WAV clips are suitable for these cues. Victory music already exists; a separate victory SFX is optional. No replacement music is needed.

## Verification (2026-12-06)

Executed in isolated `.qa` APPDATA:

- `test_game_juice.gd`: 29 checks; all preview states, 1x/2x/4x, reduced motion/intensity zero, seeded simulation invariance, cleanup, unchanged run, missing SFX, custom authored Motion/Portrait transforms, debug navigation gate; screenshots at 720p/1080p.
- `test_music.gd`: 25 checks; MP3 decode/loops/transitions, no restart/overlap, bounded SFX voices and duplicate throttling. Uses isolated ghost history and resolves pending rewards before the next shop.
- `test_scene_shop_input.gd`, `test_scene_battle_ui.gd`, `test_scene_ui.gd` (39), `test_hanging_drag.gd`, `test_ui_polish.gd` (39), `test_relic_ui.gd`, `test_chaos_ui.gd`, `test_history_ui.gd` (20): passed.
- Headless data system (46), data migration (160 battles, zero mismatches), star scaling (114), Relics (215), Chaos (168), local history (50), recovery (63), and history integration (136 checks / 21 battles / 12 local encounters): passed.
- Balance-editor server: 10 tests passed. Initial sandbox denied localhost sockets (WinError 10013); rerun with approved localhost access succeeded.
- Actual Godot MCP inspected the lab scene tree and ran an isolated lab harness with an explicit success property, captured its runtime viewport and reported zero native errors/warnings. Screenshots were visually inspected, including 720p and 1080p CLI captures.

Release visibility was checked through the debug/development gate; no exported release binary was built. Optional SFX cannot be audibly reviewed until assets are assigned. The update has not been committed to Git.

## Supplied action SFX

`assets/audio/sfx/` contains the 14 supplied MP3 clips. Config Sounds maps reroll, sell, sellcoin, upgrade (starup), freeze, and unfreeze (source spelling unfeeze). A successful sale layers sell + sellcoin; marketplace registration grants no gold and only plays sell. Sound Variants maps attack1–5 and click1–3, selecting randomly without immediate repeats. Pitch variation defaults to ±4.5% on SFX only, with an independent decorative RNG, existing buses, mute/volume, cooldown and eight-voice limit. Missing cues stay silent. Sources in Downloads are unchanged.

## Battle review

Pause/Resume freezes event playback, active tweens, pet idle motion and particle speed while UI tooltips and scrolling remain available. Collapsible sidebars show the accumulated event log on the left and two ranked portrait columns (damage dealt / damage taken) on the right. Ally bars are green and enemy bars red; each column scales against its current maximum. Hover a row for healing and attack totals. Both sidebars start collapsed and remain available during pause and after completion. Damage excludes overkill; healing excludes overheal. Counters live only on combat copies and event snapshots.

Completion and Skip both retain the battlefield, reveal dimmed fainted pets for inspection, and offer Continue directly to rewards/shop or final run summary. The intermediate battle_result scene remains as an unused editable legacy asset. Detailed logs are held in this session, not archived in saves; reopening a completed checkpoint continues its pending reward/shop flow. Combat is still finalized before visual playback, so pause does not undo its saved outcome.
