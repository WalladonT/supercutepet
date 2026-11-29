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
- Teams contain up to five pets.
- Each pet has two equipment slots: Tool and Accessory.
- Pets can be rearranged using drag-and-drop.
- Three copies of the same pet merge into a 2-star pet.
- A 2-star pet receives 1.5x base ATK and HP, rounded upward.
- A run ends after 10 victories or losing all 3 hearts.
- Do not introduce cards, manual combat, or AI programming unless requested.

## Code Quality

- Keep combat simulation separate from visuals.
- Prefer data-driven pet and equipment definitions.
- Use typed GDScript when practical.
- Reuse existing components instead of duplicating systems.
- Maintain deterministic combat behavior.
- Preserve save-data compatibility when possible.
- Avoid unrelated refactoring.

## Visual Design

- Cute pastel 2D style.
- Round chubby animal characters.
- Clear ATK and HP indicators.
- Readable equipment icons and star levels.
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
