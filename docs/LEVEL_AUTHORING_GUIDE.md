# Level Authoring Guide
Note: references to other files in docs/ point to internal planning documents that aren't included in this repository.

**What this is:** the step-by-step process for making any level, from the lesson idea to a tested
scene. It also includes reference tables for every level field and every instruction card. Each
level's own doc (`LEVELS_05…`) gives its specific values. This guide explains *how* to apply them
and *why* each step exists.

**Replaces** `docs/new_level_guide.md` (defender-only and out of date).
**Design rules it follows:** `docs/LEVELS_04_progression_plan.md` Part A (lesson card, level types,
A3 wrong cards, A4 loopholes, one stack buffer, A6 belt sizing).

---

## The process at a glance

| # | Step | Output | Where |
|---|---|---|---|
| 1 | Lesson card | concept, takeaway, real-world tie, delivery | the level doc |
| 2 | Design the data on paper | stack frame, input, program, bank, target, belt size | the level doc |
| 3 | Check for unintended wins | a "player does X → result" table | the level doc |
| 4 | Write the text | `tutorial_text`, `win_message` | the level doc |
| 5 | Build the resource | `Resources/…/<Level>.tres` | Godot Inspector |
| 6 | Build the scene | `Scenes/…/<level>.tscn` | Godot |
| 7 | Test | every row of the step-3 table, plus the standard checks | play the scene |
| 8 | Record | tick the level doc's checklist; note anything for playtesting | the level doc |

Steps 1–4 happen **on paper first** (in the level doc). By the time you open Godot, every value is
already decided and you're just entering it. Most level bugs come from deciding values *while*
clicking through the Inspector.

---

## Step 1 — Lesson card

Fill in the four fields (LEVELS_04 A1). Two checks before moving on:

- **Can the takeaway be said in one sentence?** If not, the level is teaching two things. Split it.
- **Does the player *see* the takeaway happen?** The lesson has to be visible on the belt, the heap,
  or the status line, not only in the text. "Experience first, explanation after."

## Step 2 — Design the data

Work it out in this order, because each step depends on the one before it:

1. **The program as it should be when solved.** Write down the exact cards in order.
2. **The stack frame.** For `ALLOC name[N] (stack)`: the buffer takes slots `0…N-1` and RET_ADDR
   goes in slot `N`. (Only one stack buffer per level; see LEVELS_04 A4.)
3. **The input (`input_data`).** One item per slot it should fill. If the target needs to include
   RET_ADDR, **the input must fill the buffer exactly**. Otherwise slots are left empty, and
   `target_stack` can't describe an empty slot.
4. **The worst write.** Pick the most damaging card the player could run (usually the starting
   `strcpy`, or a decoy) and note how far it writes.
5. **The belt size (LEVELS_04 A6).** `stack_size` = enough slots to show the worst write, with at
   most about one spare slot, and the same size across connected levels. `max_width` = 600 on every
   level (the right column is reserved for the bank / palette).
6. **The starting program (`initial_queue`)**: the solved program with the level's "problem"
   applied (a gap, a stray card, a wrong card).
7. **The bank (`bank_templates`)**: only the cards needed, plus any decoys. Every decoy must lose
   (A3).
8. **The target (`target_stack`)**: the stack after a correct run, from slot 0, as far as it needs
   to go. Usually the data plus `RET_ADDR`. Leave it **empty** only if "no fault, no overflow, no UAF"
   is enough to count as a win (that's risky; see Step 3).

## Step 3 — Check for unintended wins

Make a table of everything a player might try, and predict the result. **Every row except the
intended solution must lose.** If one wins, change the data (Step 2) until it loses.

Always include these rows:

| Player does | Check |
|---|---|
| Nothing (just runs it) | Must lose. Otherwise the level teaches nothing. |
| The intended solution | Must win. |
| Deletes a card instead of fixing it | Must lose. This is the most common loophole. |
| Moves a card instead of deleting/replacing it | Must lose (stack order isn't checked, A3). |
| Adds each decoy card | Must lose. |
| Adds the right card in the wrong place | Usually wins on the stack (a known limitation). Fine if the lesson isn't about order. |
| Deletes everything | Must lose. `target_stack` normally catches this. |

**Engine behaviors that affect this table** (they're easy to get wrong):

- `target_stack` only checks the **stack**, and only as far as the target goes. It knows nothing
  about the heap.
- `gets`/`fgets` copy **however many items are left in the DataQueue** at the moment they run. Put
  them after the data is used up and they do nothing. They don't even fault on a bad pointer.
  `*buf = "…"` (WRITE) always runs.
- `strcpy`/`strncpy` write into the **most recent** stack `ALLOC`, whatever buffer name the card shows.
- Copying onto the stack before any `ALLOC` is a fault: **`NO BUFFER`** (the robot makes one trip to
  the belt; the data stays in the DataQueue).
- A stack `ALLOC` whose RET_ADDR would land past the end of the belt is a fault: **`OUT OF STACK`**.
  So a too-big buffer or a second frame that doesn't fit always loses.
- A fault doesn't stop the run. It's recorded, the rest of the program still runs, and the level is
  lost at the end.

## Step 4 — Write the text

**`tutorial_text`** (the panel at the bottom of the screen):
- **At most about 4 short lines.** The panel grows upward and will cover the DataQueue.
- **Describe the situation, never the answer.** "Something in this program crashes it" is good.
  "Delete the third card" isn't.
- Mention **controls only when they're new** in this level.
- **Red Team levels start with `RED TEAM:`** (LEVELS_04 A5).
- Leftover blank lines at the end are trimmed automatically, but don't rely on that; keep the text
  tidy.

**`win_message`** (the success screen):
- **State the takeaway**, in terms of what the player just saw.
- **Add the real-world tie** in one short sentence.
- Optionally end with a **lead-in** to the next level ("…but what if the data were longer?").
- The win screen is a fixed-size label (600 × 200). Keep it to about 3 sentences.

## Step 5 — Build the resource (Inspector)

1. **Start from the closest existing level.** In the FileSystem dock, right-click its `.tres` →
   **Duplicate…** → name it (see "Naming").
   - The cards are *embedded* in the file, so the duplicate gets its own independent copies.
2. **Open the new file and check the Inspector header shows its name** before changing anything.
   Editing the original by mistake is the most common slip.
3. Enter the values from Step 2 in this order: belt → heap → program → bank → input → target →
   goal fields → text → `lock_run`. See the field and card references below.
4. **Save** (Ctrl+S while the resource is open in the Inspector).

**Working with card arrays** (`initial_queue`, `bank_templates`):
- **Add:** click **Add Element** → on the new `<empty>` slot, click → **New InstructionData** →
  expand it and fill in the fields.
- **Remove:** use the element's delete (trash) button. Remove **from the bottom up** so indexes you
  haven't reached yet don't shift.
- **Change a card in place:** usually easier than adding and reordering. Edit its Op, Label, and
  args directly.
- **Reorder:** drag the element by its handle. If that doesn't work in your Godot version, change
  cards in place instead.
- ⚠️ **Copy/paste between elements shares the card** (both slots point at the same InstructionData,
  so editing one edits both). If you paste, right-click the pasted element → **Make Unique**. Creating
  a fresh **New InstructionData** avoids this entirely.

## Step 6 — Build the scene

1. In FileSystem, right-click the **previous level's scene** → **Duplicate…** → name it.
2. Open it, select **`MemoryController`** → **Current Level Data** → drag the new `.tres` onto it.
3. Save. Nothing else in the scene changes. Every part reads its settings from the level resource.

## Step 7 — Test

Run the scene with **F6** while it's open. **Dev keys** (debug builds only, `level_manager.gd`):
**F2** toggles 8× speed (`Engine.time_scale`, stays on across scenes), **3** forces a win. Go through:

1. **Every row of the Step-3 table.** Write down the actual result next to the predicted one.
2. **The standard checks** (every level):
   - [ ] The text panel shows the full text, nothing is cut off, and there's no gap at the bottom.
   - [ ] The belt has the planned number of slots, doesn't overlap the bank, and the worst write is
         visible.
   - [ ] Defender: the bank is visible with only the planned cards. Attacker: the bank is hidden and
         the palette is shown.
   - [ ] Run is locked or unlocked as planned. Step works.
   - [ ] **Reset partway through** → the program, input, belt, and labels go back to the start; the
         panel text and Run lock are unchanged.
   - [ ] The win screen shows the `win_message` in full.
   - [ ] The Output panel shows no new errors or warnings (debug prints are fine).

## Step 8 — Record

Tick the level doc's checklist, and note anything that felt off for the playtest pass (unclear text,
too many Step presses, a confusing loss message). Don't fix design problems mid-test. Note them, and
decide afterwards.

---

## Reference: LevelData fields

| Field | Defender | Attacker | Notes |
|---|---|---|---|
| **Conveyor Data → Stack Size** | ✔ | ✔ | Number of belt slots (A6). |
| **Conveyor Data → Max Width** | 600 (default) | 600 (default) | Belt width in pixels; the slots shrink to fit. Leave at 600. |
| Conveyor Data → Starting Items | — | — | Not used by the engine. Leave it empty. |
| **Heap Data** | keep it | keep it | Keep the default HeapData even when unused: the heap stays on screen as a preview, and heap cards need it to run (**without it, heap reads and writes silently do nothing**). Heap Size 100 is fine. |
| **Initial Queue** | ✔ | ✔ (locked) | The starting program. |
| **Bank Templates** | ✔ | empty | The cards the player can drag in. The bank is hidden on attacker levels. |
| **Input Data** | ✔ | ✔ | Defender: the program's input. Attacker: the **starting payload** (Reset goes back to it). |
| **Target Stack** | usually ✔ | empty | The stack contents after a correct run, from slot 0. Not used on attacker levels. |
| Payload Palette | empty | ✔ | Composer tokens, e.g. `A`, `evil()`, `main()`. |
| **Attack Goal** | `NONE` | `RET_HIJACK` / `UAF_WRITE` | `NONE` is what makes it a defender level (bank visible, queue editable). |
| Hijack Goal | — | `EXACT` (main path) | `ANY` = any overwrite of RET_ADDR wins. |
| Hijack Target | — | e.g. `evil()` | Must match the palette token **exactly**. |
| **Win Message** | ✔ | ✔ | Step 4. |
| Payload Editor | `NONE` | `COMPOSER` | `PICKER` is cut from the main path. Ignore `SLOTS` (never built). |
| Payload Target Slot / Candidates | — | — | Picker only. Leave them at the defaults. |
| **Tutorial Text** | ✔ | ✔ | Step 4. |
| **Lock Run** | 0-1 only | off | Disables the Run button. |

## Reference: instruction cards (InstructionData)

**The Label is only display text.** It's what the player reads, but the engine behaves according to
Op, Target, and Args. **Always keep the label consistent with the fields.** A card labelled
`strncpy(input, data, 4)` with Arg Size 8 copies 8.

| Card | Op | Target | Arg Name | Arg Size | Arg Values | Label convention | Behavior notes |
|---|---|---|---|---|---|---|---|
| Stack buffer | `ALLOC` | `stack` | `input` | 4 | — | `ALLOC input[4]` | Buffer in slots `sp…sp+N-1`, RET_ADDR right after. One per level (A4). |
| Heap buffer | `ALLOC` | `heap` | `buf` | 4 | — | `buf = malloc(4)` | Adds a pointer to the PointerManifest. |
| Unbounded copy | `STRCPY` | `stack` | `input` | — | — | `strcpy(input, data)` | Copies **everything** left in the DataQueue into the most recent stack ALLOC. |
| Bounded copy | `STRNCPY` | `stack` | `input` | 4 | — | `strncpy(input, data, 4)` | Copies at most Arg Size items. |
| Unbounded heap read | `GETS` | `heap` | `buf` | — | — | `gets(buf)` | Copies everything left in the DataQueue through `buf`. **Does nothing if the DataQueue is already empty.** |
| Bounded heap read | `FGETS` | `heap` | `buf` | 4 | — | `fgets(buf, 4, stdin)` | As above, at most Arg Size items. |
| Heap write | `WRITE` | **`heap`** | `buf` | — | `H`,`i` | `*buf = "Hi"` | Writes the values through `buf`. **Target must be `heap`** or the card does nothing. Faults (SEG FAULT) if `buf` was never allocated. |
| Free | `FREE` | `heap` | `buf` | — | — | `free(buf)` | Marks `buf` freed. Later writes through it are use-after-free. |
| Return | `RETURN` | — | — | — | — | `return()` | Jumps to whatever is in RET_ADDR. Never loses on its own (A3). |
| ~~`CHECK`, `CRIT`, `NOP`~~ | | | | | | | **Don't use.** Not implemented. They'd be harmless cards that never lose (A3). |

**Arg Name has to match across cards for heap cards**, because heap cards look up their pointer by
name. For stack copies, Arg Name is currently cosmetic (they use the most recent ALLOC), but keep it
matching anyway so the label reads correctly.

---

## Naming and folders

| | Folder | Pattern | Example |
|---|---|---|---|
| Resource | `Resources/Tutorial_set/` (Ch. 0), `Resources/Chapter1/` … | `Tutorial0N_Name.tres`, `Ch1_0N_Name.tres` | `Tutorial02_CleanUp.tres` |
| Scene | `Scenes/Tutorials/` (Ch. 0), `Scenes/Chapter1/` … | `Tutorials_0N_name.tscn`, `ch1_0N_name.tscn` | `Tutorials_02_cleanup.tscn` |
| Level doc | `docs/` | `LEVELS_NN_<id>_<name>.md` | `LEVELS_05_0-2_clean_up.md` |

These follow what Tutorial 01 already uses. Change the pattern freely, but keep it consistent within
a chapter.

---

## Common slips

1. **Edited the original instead of the duplicate.** Check the Inspector header.
2. **Label doesn't match the fields.** The card says one thing and does another.
3. **`WRITE` with Target `stack`.** The card silently does nothing.
4. **No Heap Data.** Heap reads and writes silently do nothing, so a "stray heap card" can't lose.
5. **Input doesn't fill the buffer**, so `target_stack` can't include RET_ADDR, and deleting the ALLOC
   wins.
6. **A trailing newline or extra lines in the text.** Keep `tutorial_text` to about 4 lines.
7. **Pasted card shared between slots.** Use Make Unique.
8. **`hijack_target` spelled differently from the palette token** (`evil()` vs `evil`).
9. **Forgot to set Current Level Data in the new scene.** It still loads the previous level.
