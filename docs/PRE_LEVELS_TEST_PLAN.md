# Pre-Levels Test Plan
Note: references to other files in docs/ point to internal planning documents that aren't included in this repository.
**Purpose:** before authoring the first real level set, check the systems underneath it: level load,
Reset, input locks, verdicts, Step/Run parity, the payload editors, and edge cases. Earlier testing was
mostly the "happy path". This plan targets state that leaks between runs, interactions that happen at
the wrong moment, and inputs at the boundaries.

**Prerequisites (all applied 2026-10-01):** Reset rebuilds the level through the shared
`_initialize_level()` (split out of `_ready()`, `reset_queue` flag retired), the palette is
re-enabled on Reset (`set_enabled(true)`), and `InstructionQueue.set_editable()` locks the program on
attacker levels and during runs.

> **Context for a fresh session:** Godot 4 / GDScript educational game (C memory bugs as a factory).
> The user applies all code changes themselves. Show snippets and use Inspector steps, and don't edit
> `.gd/.tscn/.tres`. Key files: `Scenes/level_manager.gd` (`_initialize_level`, button handlers),
> `Scripts/memory_manager.gd` (`check_win_condition` + `_verdict_*`), `Scripts/RobotWorker.gd`
> (action queue / tweens), `Scripts/DataQueue.gd`, `Scripts/ByteStore.gd`, `Scripts/InstructionQueue.gd`.
> Design docs: `docs/ATTACKER_FRAMEWORK_*.md`. Deferred items: `docs/notes.md`.

**How to record:** tick each box, and for any failure write down what you saw next to it. Bring the
failures back as a list. **Only the robot (animated) path is live**; `execute_instruction()` is unused,
so test by playing.

**Levels on hand:** `Level_Test` (defender, bank + starting program) · `Test_Level_Data` (check what it
is) · `Crash_Test_Level` (RET_HIJACK) · `Attacker_Level_Test` (RET_HIJACK EXACT) · `Composer_level`
(RET_HIJACK + composer) · `UAF_Test_level` (UAF_WRITE + composer).

---

## Priority 1: likely bugs (do these first)

- [x] **Reset during auto-run.** Start Run, then press Reset while the robot is mid-move.
  **Expected:** a clean start state (queue restored, payload restored, stack/heap empty, no overlay).
  **Suspected failure:** the move that was already in flight finishes after the reset and fires its
  callback (`RobotWorker._on_arrive`) into the fresh level. Watch for a stack/heap cell written right
  after Reset, a payload box missing, or a pointer appearing. Cause if confirmed: `clear_queue()`
  empties the action queue but doesn't kill the running tween.
  -- I didn't notice anything in the UAF, the attacker level when going to the data queue on reset the robot would still place a data queue element that persisted through reset.  I couldn't replicate that on the composer level, as well as managed to cause a crash with this message, Trying to return value of type "Nil" from a function whose return type is "String". but don't fully know how. Similar issues in crash_level test, grabbing data after resetting.  Similar in the normal defense level, level_test, pulling data after reset.
  * As a note, I'm not testing test_level_data on these since it seems to be an older version of Level_test, and would like your opinion on deleting it.
- [x] **Reset during Step** (Step once so the robot is mid-move, then Reset). Same expectations as above.
  -- Seems to be similar issues, I only got the copying of data to break on crash_test and level_test, but I think it's more a matter of it being the right level type and reseting during the right step
- [x] **Reset, then Run again, 3×** on the UAF level. Each run should give the same verdict, and the
  win overlay should appear once per run.
  -- Seems to work for all 3 runs and reset
- [x] **No duplicated signals:** press Reset ~5 times, then Run. Status messages and the overlay fire
  once each, not 5–6 times.
  -- to to work for all runs

## Priority 2: Reset and load (every level)

For **each** level, load it and write down what you see, then Run it, Reset, and check the state
matches what you wrote down.

- [x] Instruction queue shows `initial_queue`, in order.
- [x] Bank shows `bank_templates` (empty on attacker levels).
- [x] DataQueue shows `input_data` (empty on composer levels).
- [x] Palette is visible **only** on COMPOSER levels, and its cards are draggable **after** Reset.
- [x] Picker (if any PICKER level exists) is visible only on PICKER levels. After Reset it **keeps the
  player's chosen value** (`reapply_picker`).
- [x] Pointer manifest is empty after Reset. Heap blocks are gone. Conveyor slots and labels are cleared.
- [x] Overlay is hidden and status reads "Idle".
- [x] Robot returns home.
- [x] `Level_Test` Reset returns its `alloc, strcpy` starting program (the intended new behavior),
  **and** anything you dragged in from the bank is gone.
  The reset on most levels seemed to work fine, with most of the attacker levels resetting properly, and either not letting instructions be moved, having no instructions in the bank, and showing only the necessary parts.
  The two main issues were 1: with the defender level it worked fine, but I noticed the instructions don't have a way to be removed from the instruction queue once added, which while unrelated is an issue needed to be fixed, unless I missed how to do that.  2: In Crash_test_level, there was really no interaction, where it had the data queue and instruction queue, however neither are editable, there is not other interactables on the screen, despite it being a ANY override

## Priority 3: input locks

- [x] **Attacker levels:** instruction cards can't be dragged or reordered, before, during, or after a run.
      All seems to work properly, nothing out of hand.
- [x] **Defender levels, idle:** cards reorder, and bank → queue drops insert at the drop position.
      It does seems like all of the processes work, but there is no mid run method to fail out it would seem if you put in really wrong commands, for example I used some of the heap operations and it still tried putting data into the heap with there being nothing in the data queue, and even added in the end an HI! to it.
- [x] **Defender levels, during run:** reordering and bank drops are refused. After Reset they work again.
      All seems to work properly, not able to edit during run and properly resets
- [x] **Composer:** palette drags and DataQueue click-to-remove are refused during a run and work again after Reset.
- [x] **Picker:** the dropdown is disabled during a run and enabled after Reset.
- [x] Drag a palette token and release it **outside** the DataQueue: nothing is inserted, the ghost
  disappears, and the source card returns to full opacity.
- [x] Start dragging, then press Run with the mouse still held (if you can). The ghost shouldn't be left
  stuck on screen.

## Priority 4: verdicts (one row per outcome)

| Level / setup | Action | Expected |
|---|---|---|
| RET_HIJACK **ANY** (Crash_Test) | payload overflows into RET_ADDR | win, custom `win_message` |
| RET_HIJACK ANY | payload fits the buffer | loss "never overwritten" |
| RET_HIJACK **EXACT** | `evil()` lands on RET_ADDR | win |
| RET_HIJACK EXACT | a wrong token lands on RET_ADDR | loss "hijacked to 'X' but target was 'evil()'" |
| RET_HIJACK EXACT | overflow ends *before* RET_ADDR | loss "never overwritten" |
| UAF_WRITE | non-empty payload | win |
| UAF_WRITE | empty payload | loss "nothing written through freed pointer" |
| UAF_WRITE (temporary edit) | `gets` moved before `free` | loss (pointer was still valid) |
| Defender (Level_Test) | leave `strcpy` + long payload | loss "Buffer overflow in 'input'" |
| Defender | fix with `strncpy` | win (or a target_stack match/mismatch as authored) |
| Defender (temporary) | alloc_heap → free → write | loss "Use-after-free" (the defender rule still fires) |
| Any level (temporary) | `free` a pointer that doesn't exist | loss "Fault: INVALID_FREE" (a fault beats every verdict) |

- [-] All rows above behave as expected.
      Most do, defender level not allowing instructions to be removed made issues for checking if it worked since it will always have the unbounded strcpy.  I tried putting strncpy before it, which I think technically would work, but it failed due to adding 5 things in, but should just override the first item, right?  As well it should fail but becuase there's not enough data to copy, right?
- [x] RET_HIJACK EXACT: `evil()` is placed *before* RET_ADDR and a wrong token *on* it → loss (only
  the RET_ADDR slot counts).

## Priority 5: Step vs. Run

- [x] Same level, same payload: all Step presses vs. one Run give the **same verdict and end state**.
- [x] Step a few times, then press Run. It continues from where it was and doesn't restart or skip.
- [x] Press Run twice quickly. No duplicate actions and no double verdict.
- [x] Mash Step while the robot is moving. Presses are ignored while it's busy, and no steps are skipped.
- [x] Run a level whose queue is empty. Nothing crashes. Note whether a verdict appears (currently it
  probably doesn't; decide whether that's OK).  It did not show a verdict, I would like to have it do a popup to say you don't have anything so it won't run, but for times sake maybe just have it immediately fail on run.

## Priority 6: boundaries and robustness

- [x] **Payload longer than the whole conveyor** (e.g. 12+ tokens on an 8-slot stack). No crash.
  Writes past `stack_size` are dropped silently. Check that the conveyor doesn't error.
- [x] **Payload much larger than the heap block** on the UAF level (e.g. 10 tokens into `malloc(4)`).
  Still a UAF win, and the heap visual doesn't break.
- [-] Heap op on a level with **no `heap_data`**: a "NO_HEAP" fault, not a crash.
      Couldn't seem to get this to work, most would go to their own fail messages depending on the level.  This was meaning putting a heap write in where there is not pointer or anything, right?
- [x] `malloc` larger than `heap_size`: a "HEAP_OOM" fault.
- [x] Composer: insert tokens at the start, middle, and end. Click-to-remove each position. Order is
  preserved.
- [x] Watch the Godot **Debugger → Errors** tab during every test above. Record any red error even if
  the game seemed fine.

## Priority 7: visuals and messaging (cosmetic, record only)

- [x] The UAF freed block turns grey on `free` and blue again when it's written through the dangling pointer.
- [-] The pointer entry shows the FREED state and flashes on dereference.
      Does not seem to show the freed state, but does flash on dereference.
- [x] Known and deferred, no need to report: the win overlay is always green "SUCCESS", and the loss
  header says "CRITICAL FAULT" even on "Attack failed" losses.

---

## After testing

Bring back: the failed boxes with notes, plus any Debugger errors. Fix Priority 1–3 failures before
authoring levels. Priority 6–7 findings can go to `notes.md` unless they crash the game.
