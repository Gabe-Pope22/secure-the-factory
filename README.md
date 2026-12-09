# Secure the Factory

An educational puzzle game about C memory-safety bugs, built in Godot 4.6 as an M.S. Computer Science
project at Colorado School of Mines.

The game models a C program's memory as a factory. The stack is a conveyor belt, the heap is a storage
area tracked by a pointer manifest, and a robot worker carries every piece of data so you can watch
exactly where it lands, including when an overflow lands on the return address. Players fix vulnerable
programs by rearranging instruction cards. In Red Team levels they switch sides and build the payload
that exploits the bug.

**Final report:** [report/Secure_the_Factory_Report.pdf](report/Secure_the_Factory_Report.pdf)

## Running the game

1. Install [Godot 4.6](https://godotengine.org/download) (standard version, not .NET).
2. Open Godot, choose **Import**, and select `project.godot` in this folder.
3. Press **F5** (or the Play button) to start at the main menu.

### Controls

- **Defender levels:** drag cards from the instruction bank into the program, drag them to reorder, and
  drag a card off the panel to delete it.
- **Red Team levels:** the program is locked. Drag tokens from the byte palette into the data queue, and
  click a token to remove it.
- **Run** executes the whole program, **Step** runs one robot action at a time, and **Reset** restores
  the level.

Debug builds (running from the editor) also have developer keys: **F2** toggles 8× speed, **F3** forces
a win, **F1** returns to the main menu, and **F4** opens level select.

## Levels

| Chapter | Levels | Topic |
|---|---|---|
| 0: Tutorial | 0-1 Controls, 0-2 Clean Up, 0-3 Build It | How programs, the stack and the robot work |
| 1: The Stack | 1-1 Too Long, 1-2 It Grew, 1-3 Off By One, 1-4 Red Team: Aim It, 1-5 Patch Your Exploit | Buffer overflows, bounded copies, return-address hijacking |
| 2: The Heap | 2-1 Order Matters, 2-2 Heap Overflow, 2-3 Too Soon, 2-4 Red Team: Dangling, 2-5 Heap Capstone | Allocation, heap overflow, use-after-free, leaks |

Chapters 1 and 2 each end with a Red Team level followed by a level where the player's own payload is the
input and they have to patch the program so it fails.

## Project layout

| Path | Contents |
|---|---|
| `Scenes/` | `Level.tscn` (the one scene every level runs in), its component scenes, and the menus |
| `Scripts/` | Component scripts, including `memory_manager.gd` (simulated memory and win/loss verdict), `RobotWorker.gd` (animated execution) and `GameFlow.gd` (level progression) |
| `Resources/` | Data classes (`LevelData`, `InstructionData`, ...) and the levels themselves. Each level is a single `.tres` file in `Tutorial_set/`, `Chapter_1/` or `Chapter_2/`, listed in order by `Level_Management/LevelSequence.tres` |
| `docs/LEVEL_AUTHORING_GUIDE.md` | How to design and build a new level as data, including engine behaviors level designers need to know |
| `docs/PRE_LEVELS_TEST_PLAN.md` | The 36-check system test plan run before the levels were built |
| `report/` | The final project report |

The other `.tres` files directly in `Resources/` (such as `Level_Test`, `Crash_Test_Level` and
`UAF_Test_level`), `Scenes/test_level.tscn` and `Scenes/Debug/` are development test files. They aren't
part of the level sequence.

## Adding a level

Duplicate an existing level resource, edit its values in Godot's Inspector, and add it to a chapter in
`Resources/Level_Management/LevelSequence.tres`. No new scripts or scenes are needed. See
`docs/LEVEL_AUTHORING_GUIDE.md` for the full process.

## Use of AI tools

Claude Code (an AI coding assistant) was used as a supporting tool during development, for help with
coding problems, for expanding the test plan, and for drafting the design documentation in `docs/` from my
designs and notes. The concept, architecture and levels are my own, and every code change was applied and
tested by me. See the report for details.
