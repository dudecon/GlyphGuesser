# Glyph Guesser: Three-Axis Toybox

| | |
|---|---|
| Author | dudecon |
| Date | 2026-12-12 |
| Status | Draft |
| Code target | `GameGodot/` (Godot 4.8 shell) |
| Rules oracle | `Reference/glyphguesser.py` |

## Overview

Glyph Guesser is a one-solution puzzle. A secret arrangement of glyphs is the lock; the player commits glyphs into slots until the arrangement matches. `Reference/glyphguesser.py` is that puzzle with locate turned down: the library is under the fingers, transport is instant, and the work is placement plus how chatty the feedback is.

This doc keeps that core and adds three axes — **locate**, **transport** (move or, only via combiner, rewrite), and **place**. A **skin** draws the session. A **hint** tells you about the rolled assignment. A metaphor is only a skin. Jigsaw and lattice are hint neighborhoods: each glyph carries a clue about the cells around it (classically up to 4 neighbors, ostensibly up to 8). A few pairs are setup errors, so the axes are not a free mix. The first playable skin is the schematic terminal (startup, `&`, `~`). The book pile, the lock, the belt, and a 3×3×3 lattice come after, as presets of the same session. Destination and the rest of Fledgeling stay next door.

## Background & Motivation

REPL globals: `DUPLICATES` false, `HOWMANY` true, `WHICH` false, `WHERE` false, `NumGlyphs` 36, `SeqLen` 3, `Guesses` 0. `compute_glyphs` slices `GLYPH_LIBRARY`, or shuffles and takes a prefix. `choose_sequence` uses `random.choices` if duplicates are on, else `random.sample`, and clamps length to the pool. Startup feedback is count only.

`&` **writes** duplicates true, `WHERE` true, `WHICH` true, length 5, Latin `A–Z` (26 from `A`), rerolls, and sets `Guesses = 0`. It does not write `HOWMANY`. From a fresh boot, `HOWMANY` stays true.

`~` **writes** duplicates true, `WHERE` true, `WHICH` false, length 60, shuffled pool of 6, and rerolls. It does **not** set `Guesses`. From a fresh boot the count is still 0 only because nothing has incremented it. `!`, `+`, and `*` zero `Guesses`. `#`, `@`, `$`, and `^` do not. `^` flips duplicates and does not reroll.

`*` caps, copied not "fixed": Latin 26, alphanumeric 36, Greek 23 from `Α`, Cyrillic 32 from `А`, Armenian 36 from `Բ`, or `R`.

**Index map, then membership, then repeat.** If `N <= 10`, the guess is all digits, and the pool is not all digits, map each digit with Python `(int(d) - 1) % n` before any other check. In GDScript that is `posmod(int(d) - 1, n)`, not `%` (truncated `%` makes `(0 - 1) % n` into `-1`). `0` is the last glyph. Then reject any glyph not in the pool. Then, if the mapped length is 1, repeat it to `SeqLen`. `"3"` becomes one glyph repeated. `"03"` becomes two glyphs and is not repeated. The `"extracted from indicies"` print sits behind `pr=True`; the loop passes `pr=False`, so that line never shows. Do not port it. `%` help still mentions the wrap when the trick is live.

**Feedback.** When `WHERE` is on, always print the ruler and the hits, then:

- If `where_suppresses_other_text` (default **on**, which is what Python always does): stop. No WHICH, no HOWMANY, and no `that's not correct`.
- If the flag is off: fall through to the list below.

When WHERE did not stop the function:

1. If `WHICH`: echo every guess glyph that occurs anywhere in the secret (non-consuming), then count exact slot matches. WHICH wins over HOWMANY.
2. Else if `HOWMANY`: non-consuming count of guess slots whose glyph occurs in the secret.
3. Else: `that's not correct`.

The ruler and the hit line are each prefixed with three spaces (`goodpositions = '   '`, then `"|_._"` repeated and cut to `SeqLen`).

**Non-consuming membership is the rule.** `if gl in secret_sequence` does not use up a copy. Secret `AAB`, guess `AAA`: HOWMANY is 3 and WHICH echoes `AAA`. A consuming count would be 2. WHERE-on with suppress on prints the ruler and hits and no count sentence. `&` turns WHICH on and, while WHERE stays on, that echo must not appear.

Win is exact equality after `Guesses` increments (the winning try counts). Flavor uses `numcombos() // 2` (`N**L` with duplicates, else the falling product). Python 3 then uses true division: `"just "` if guesses `< midpoint/4`, else `"only "` if `< midpoint/2`. A **separate** test prints the celebration if guesses `< midpoint/7`. That band sits inside `"just"`, so both lines print together. `Reference/glyphguesser Py2.7.py` is an ancestor (its WHICH block is not gated on `not WHERE`, and it has no ruler).

`GameGodot/` is `project.godot` plus `icon.svg` and the editor sidecar `icon.svg.import`. Name GlyphGuesser, features 4.8 and GL Compatibility, Jolt, stretch `canvas_items` / `expand`. No `run/main_scene`, no scenes, no scripts.

The corner that motivates the split: a jigsaw is hard to find and hard to seat; this REPL is easy to find and hard to seat; Librarian is a jumble that is easy to seat; a belt adds a queue before the commit. Lockpicking is the same 1D guess if set-points are numbered. One solution, like a maze, a lock, or a riddle. The Witness is 2D because play stays on a surface. What makes a jigsaw or a lattice a puzzle is the clue, not the picture. A classical jigsaw piece speaks about at most four orthogonal neighbors: a trapezoid socket on the north edge is a claim about the piece above it. A lattice cell ostensibly speaks about at most eight (those four, plus the diagonals). The same positional clues fit on a line, as left and right. Sudoku is the same family of logic puzzle with a different predicate: spatial exclusion inside a row, a column, and a box. A camera on a board, or a volume of silent cells graded one by one, is still a line. Schematic view, exposed knobs, no mandatory fiction, no luck as difficulty. Subroutines are a seam, not a system.

## Goals & Non-Goals

**Goals.** One core. Locate, transport, and place are separate choices, with an explicit list of illegal pairs. Skin draws; hint informs. Presets for fresh-boot startup, `&`, and `~`, plus book, lock, belt, and lattice. Schematic terminal before art. Index order, repeat-one, non-consuming match, suppress, and `^` without reroll explicit. One 3D arrangement whose spatial rule has a single filling. Positional clues named for the line (degree ≤ 2), the jigsaw (degree ≤ 4), and the lattice (degree ≤ 8), plus Sudoku-style exclusion as the same hint family. Rules as a `Resource`.

**Non-goals.** No Fledgeling sim, campaign, accounts, or galaxy. No promise to ship every metaphor. No Jolt pile. No silent Wordle-consuming `&`. No subroutine economy. No Destination opponent. No jigsaw, positional-clue, or exclusion preset until a roll can refuse a non-unique constraint signature. No Witness walk and no card index until those actions have their own verbs.

## Proposed Design

### Core

A glyph is a pool character. The library is an ordered pool of length `N`. A slot has an id and a `Vector3i` (z = 0 on a line or grid). The **canonical target** is slot → glyph. Win on a line is string equality. Win on a lattice is equality of the 27-cell map.

At roll, `seq_len` must match the topology. `LINE`: `seq_len` is the cell count. `GRID` / `LATTICE`: overwrite `seq_len` from `w*h` or `w*h*d` and show that on the setup screen. `face_gated` is ignored unless topology is `LATTICE`.

**Locate** (modes that have a PR): `FINGERTIPS` (pool visible, type or click); `INDEXED` (pick a numbered depth or pool index; the digit trick above is the terminal form of this when `N <= 10`); `RUMMAGE` (2D pile, shuffled once per puzzle, faces readable). `SHELF` is not distinct from fingertips. Occluded, hidden, and partial-reveal have no dig or inspect verb yet; they are not enums.

**Transport** is one primary plus at most one modifier. Two exports, not one enum pretending to be a pair. `CARRY` is dropped: `HAND` with `C=1` is carry-one.

| Primary | What it does | Legal modifiers |
|---|---|---|
| `INSTANT` | Selection is the commit. | `NONE` only |
| `HAND` | Up to `C` glyphs in hand. Smaller `C` is harder. | `NONE`, `PATH`, `DECAY`, `COMBINER` |
| `BELT` | FIFO of length `B`. Only the head can be committed. Longer `B` is harder. | `NONE`, `COMBINER` |
| `TENSION` | See the lock rule. Smaller `T` is a tighter gesture, not an unwinnable lock. | `NONE` only |

`PATH`: the held glyph must cross a visible slot distance before `place` is legal. No randomness. Not a guess-walk. `DECAY`: after `D` other commits, **remove** the carried glyph from the hand. It is not rewritten. `COMBINER` is the only rewrite: published `f(a, b) → c`, default `(ia + ib) mod N`. On `HAND`, it replaces two held glyphs (needs `C >= 2`). On `BELT`, it replaces the front two queue items with one head. Any preimage is legal; the solution is the glyph that lands in the slot. Anything else, including two modifiers, or a repeating generator (the lattice) with duplicates off, is rejected in setup with one sentence.

`BELT` and `TENSION` **require** per-slot commit. Pairing either with full-string commit is a setup error. `WHERE` on a belt is ordinary WHERE for the glyph just committed (the old head), not a third feedback mode.

**Tension (one rule).** A correct depth stays seated across releases. `T` counts pins in the open gesture, never seated pins. A second `set_pin` on the same pin in that gesture replaces the stored depth and does not take another slot. **Overset** means a depth past the target on that pin; **underset** means short of it. On release, score the gesture, emit the one-line-per-pin report, then clear the gesture: exact depths stay seated, overset and underset drop, and a pin that was already seated is updated the same way (exact stays, wrong drops). After that the gesture is empty, so `T=2` and `L=5` seat in three gestures. `T >= L` is legal. Undo drops the last seated pin. No random slip. Win when every pin matches the rolled depths. Release does not clear seated pins, and it does not keep only `T` of them.

**Place.** Full-string is the REPL. Per-slot commits one slot and leaves the others. Feedback for string and per-slot glyph commits uses the WHERE rule above. Tension uses the release report instead of that paragraph: one line per pin in the gesture, `seated`, `overset`, or `underset`.

| Flag | Role |
|---|---|
| All feedback off | Right or wrong only (`that's not correct`). |
| `HOWMANY` / `WHICH` / `WHERE` | As in the background. Suppress default on. |
| `CONSUMING` | Off. Never on inside `&`. |
| `label_gaps` | Hint. Draw the target glyph on an empty slot. Place export. The skin does not invent it. |
| `face_gated` | Lattice preset only. WHERE covers the current slice. A read of hits, not a socket on the glyph. |
| `commit_partial` | Per-slot. Forced on for belt and tension. |

The setup screen shows words ("rummage / hand / where"), never a 1–10. PR3 radios only include modes that PR can already apply (`FINGERTIPS`, `INDEXED`, `INSTANT`). Hand, belt, tension, and modifiers appear when their PR lands.

**Chords vs full snapshots.** The terminal chords write only what the REPL writes. The named resources below are the fresh-boot result of that chord (and our extra flags at their defaults). Loading a resource replaces rules; it is not a mid-session `&` keystroke. `Guesses` is session state, not a field of the resource.

| Corner | What you can rely on |
|---|---|
| Startup | Fingertips, instant, no modifier, full-string, line. HOWMANY on, WHICH off, WHERE off, suppress on, consuming off, `label_gaps` off. `N=36` source `N`, `L=3`, duplicates off. `Guesses` starts 0. |
| `&` fresh | Same locate/transport/commit. Writes above, plus HOWMANY still on, suppress on, consuming off, `label_gaps` off. `Guesses` set to 0. |
| `~` fresh | Same, but WHICH off, WHERE on, `N=6` source `R`, `L=60`, duplicates on. Chord does not zero `Guesses`. |
| Librarian | Rummage, hand `C=1`, per-slot, `label_gaps` on, WHERE on, suppress on. `N=12`, `L=8`, duplicates off, line. |
| Library, unlabeled | Same pile and hand, `label_gaps` off, WHERE off, HOWMANY on, WHICH off. A count still shows. |
| Factory | Fingertips, belt `B=4`, modifier none, per-slot. WHERE on the committed head, suppress on. `N=6`, `L=8`, duplicates on, source `R`. |
| Lock | Indexed, tension `T=2`, per-slot forced, release report. `N=6` depths, `L=5` pins, duplicates on. |
| Lattice | Fingertips tray, hand `C=1`, per-slot. The `+1` filling below. `face_gated` on, `show_all_slices` false. `N=7`, duplicates on, 3×3×3, `seq_len` overwritten to 27. Positional clues off until the prover. The flat slices are the skin. |

Startup, fresh `&`, and fresh `~` are the acceptance presets. Files: `startup.tres`, `ampersand.tres`, `big_grid.tres`. Do not name `&` `wordle`.

### One solution

Store the slot→glyph map, not a required history. Instant, hand, path, belt, and decay do not rewrite glyphs. Decay only deletes a carried glyph. Tension is solved when every seated depth matches. Combiner: several histories, one board. Order matters on a line. Feedback does not change the target.

**Lattice rule (this is the 3D part).** Roll one root glyph. Cell `(x,y,z)` must hold pool index `(root_index + x + y + z) mod N`. Along every grid edge in +x, +y, or +z the index changes by exactly `+1` mod `N`. The grid is a DAG in those directions, so the root fixes every cell and every root has exactly one filling. No search. Cells that share `x+y+z` share a glyph, so this generator repeats. Duplicates off is illegal for it, same setup sentence as the other bad pairs. The fresh preset keeps duplicates on, `N=7` (sums `0..6` are distinct glyphs; the cube still repeats). That check is not the pool floor: terminal `*` still uses `max(N, 2)` and `+` still uses `max(L, 1)`, matching the oracle. Face-gated WHERE is how you **read** a slice. It is not the correctness rule. A cube of independent cells would be a line with a viewport.

**Facing.** A view is `(axis, slice)` with axis in `{X,Y,Z}` and slice in `{0,1,2}`. The visible cells are those whose coordinate on that axis equals `slice` (a 3×3, including the middle slice). The center `(1,1,1)` is on every axis when `slice == 1`. `rotate` cycles the axis. `nudge_slice` cycles 0, 1, 2. `show_all_slices` defaults **false**. When it is on, print all nine slices. The player may turn it on mid-puzzle; the preset only picks the start. v1 drawing is flat `Control` slices. No orthographic props, no Jolt, no gravity.

Win is equality of the 27-cell map, which is the same test as "satisfies the edge rule and matches the rolled root."

The cube earns a layout because a cell can tell you about the cells around it. The `+1` rule is the filling that keeps one solution. Face-gated WHERE reports hits on the slice you are looking at. It does not print a socket. Positional clues on this preset wait with the other clue modes. Until they exist, do not describe the cube as a jigsaw.

### Hint

A hint tells you about the rolled assignment. A skin draws. Feedback, gap labels, positional clues, and exclusion are hints. Lights, if they ever exist, are hints about that assignment. None of these is a second win condition. The lock still wins on seated depths. Everything else still wins on the map.

| Hint | What you learn |
|---|---|
| Feedback (`HOWMANY`, `WHICH`, `WHERE`, suppress) | Count, membership, or slots, as in the background. After a commit. |
| `label_gaps` | The target glyph, drawn on an empty slot. |
| Positional clue | What the neighbor in one direction must be, read off the glyph in this slot. |
| Exclusion | Which glyphs a named region may not repeat. Sudoku is the familiar case. |

**Positional clues.** Each pool glyph may publish one annotation per direction in the active neighborhood. The annotation is a claim about the rolled neighbor in that direction. A layout is doing puzzle work when those claims exist. Silent cells in a grid are a line with a viewport.

The worked annotation is a socket. The north edge reads "trapezoid socket." That is a claim about the south edge of the northern neighbor. Complementary sockets match. The player uses the claim the way a jigsaw uses a tab. The schematic may show the annotation as text. A drawing of tabs does not own the rule.

| Neighborhood | Directions | Degree |
|---|---|---|
| Line | previous, next | ≤ 2 |
| Jigsaw | N, E, S, W | ≤ 4. Classical orthogonal adjacency. Border cells have fewer. |
| Lattice | N, NE, E, SE, S, SW, W, NW | ≤ 8. Diagonals count. This is the "up to 8." |

The line is the same hint on `LINE`. It needs no grid and no new skin. Jigsaw and lattice name these neighborhoods. They do not name art.

Adjacency-as-the-only-clue can light two fillings and still crown the rolled one. That is a guess. No adjacency export, and no positional-clue preset, until a roll can refuse a non-unique neighbor signature.

The lattice *preset* further up is the 3×3×3 `+1` filling, drawn as flat slices. Its center cell has six axis-neighbors. That six is not this eight. The eight is the 2D neighborhood for a lattice of clues. On the cube, a positional clue would state the neighbor along a listed direction, and those statements would follow from the root. Shipping either reading waits on the prover.

**Exclusion.** Sudoku sits in this family. The published constraint is spatial exclusion: a glyph appears once in its row, once in its column, and once in its box. Sockets say what must sit across an edge. Exclusion says what must not sit inside a region. Both constrain one assignment. The clues are the givens plus that rule. Exclusion is not a typeface and not a skin. It is not one of the seven PRs. It waits on the same uniqueness bar: the roll refuses a signature that admits two fillings.

### Skins

A skin draws. It does not own rules and it does not own hints. If it cannot show a mode, it says so and uses the schematic. The lattice preset and a later jigsaw neighborhood can both use this schematic. The names belong to the hint.

**Terminal (ship first).** `LineEdit` and history. Instant, full-string, feedback as specified, three-space ruler. Normalize lives in the session.

**Library.** Rummage plus hand. `label_gaps` is the hint that makes the seat easy. The unlabeled preset is the same skin with that hint off and WHERE off.

**Lock.** Numbered pins and depths. `T` is the open gesture, which release clears after the report, so seated pins are not stuck counting against `T`. Undo drops the last seated pin. A modeled cylinder would still be 1D. Not a renamed column.

**Factory.** A real FIFO. Enqueue at the tail, commit the head into one slot, pop. Not a renamed column. Combiner stays off in this preset.

**Lattice slices.** Flat slices, facing as above, hand of one, snap the held glyph into a cell. The `+1` filling and any later positional clue live in the session. This skin only shows the slice.

Witness (a walk that **is** the guess) and a card index (open a drawer) need their own verbs. They are not `PATH` and not decay's `D`. Not presets.

### Toybox

One setup screen: locate, primary transport, modifier, place flags, knobs (`N`, `L`, `C`, `B`, `T`, `D`, sizes, alphabet, duplicates, consuming, suppress, `label_gaps`, `face_gated`, `show_all_slices`, seed), metaphor, preset list. A metaphor suggests and does not lock. Illegal pairs fail before roll. Theme is `SCHEMATIC` only.

Chords on the terminal: `% # @ $ ! + * ^ & ~`. `^` prints "next roll."

### Godot shape

`GameGodot/puzzles/puzzle_rules.gd`, `glyph_pool.gd`, `puzzle_session.gd`, `puzzles/presets/*.tres`, `views/metaphor_view.gd`, `views/terminal_view.gd`, `main.tscn`, `main.gd`. Set `run/main_scene` in the terminal PR. The session holds no `Control`s. Leave stretch as it is. No InputMap while the terminal is a `LineEdit`.

```mermaid
flowchart LR
  presets[Preset tres] --> rules[PuzzleRules]
  rules --> session[PuzzleSession]
  view[MetaphorView] -->|signals| session
  session -->|feedback, pool, win| view
```

Session methods and the state they touch:

| Signal / call | Effect |
|---|---|
| `new_puzzle(rules)` | Roll pool and target. Overwrite `seq_len` from topology. Clear hand, belt, gesture, seated pins. |
| `submit_line(raw)` | Full-string only. Error if belt, tension, or `commit_partial`. Normalize, then the WHERE rule. |
| `pickup(i)` | `HAND`: push onto the hand if `size < C`. |
| `enqueue(i)` | `BELT`: push the tail if `size < B`. |
| `place(slot)` | Commit the hand glyph or the belt head into that slot. Pop it. Decay counts a commit. |
| `combine()` | The only rewrite. Two hand glyphs, or the front two of the belt. |
| `release_tension()` | Score the gesture, emit one line per pin, seat exact depths, drop overset and underset (an already seated pin updates the same way), then clear the gesture. |
| `undo_seated()` | Drop the last seated pin. |
| `set_pin(pin, depth)` | Store `depth` on that pin in the open gesture. Same pin replaces and does not take another slot. A new pin is refused when the gesture already has `T` pins. `T` ignores seated pins. |
| `rotate()` / `nudge_slice()` | Facing only. |

`normalize_guess` is the index map, membership, and length-1 repeat, in that order.

### Subroutine seam

Append every call above (name, args). The on-screen transcript stays the guess list from PR2; the log does not replace it. A later binder replays through these methods. No mastery detector and no power budget. The log must not gate the book, the lock, the belt, or the lattice.

## API / Interface Changes

Before: REPL globals and chords. After: a resource and the methods above.

```gdscript
enum Locate { FINGERTIPS, INDEXED, RUMMAGE }
enum Transport { INSTANT, HAND, BELT, TENSION }
enum TransportMod { NONE, PATH, DECAY, COMBINER }
enum Topology { LINE, GRID, LATTICE }
@export var locate: Locate = Locate.FINGERTIPS
@export var transport: Transport = Transport.INSTANT
@export var transport_mod: TransportMod = TransportMod.NONE
@export var duplicates: bool = false
@export var howmany: bool = true
@export var which: bool = false
@export var where: bool = false
@export var where_suppresses_other_text: bool = true
@export var consuming_match: bool = false
@export var label_gaps: bool = false
@export var commit_partial: bool = false
@export var face_gated: bool = false
@export var show_all_slices: bool = false
@export var num_glyphs: int = 36
@export var seq_len: int = 3
@export var hand_limit: int = 1
@export var alphabet: String = "N"
@export var seed: int = -1
```

Also export `belt_len`, `tension`, `decay_moves`, and lattice/grid size. No adjacency field, no positional-clue field, and no exclusion field until a prover PR. `submit_line` returns `ok`, `normalized`, `won`, `lines`, and `kind` (`where|which|howmany|none|reject`).

## Data Model Changes

Greenfield. Python remains the oracle for the three old presets.

Runtime: pool, target aligned with slot ids, `Guesses`, hand, belt order, gesture, seated pins, facing. Do not write the target into the transcript. `label_gaps` may draw it; that is the knob, not a log leak. Topology is built at roll, not as sixty nodes for `~`.

**Midpoint.** With duplicates on, or for any generator that repeats (the lattice), the count is `N**L`. Do not use the falling product there: it hits 0 once `L > N`, and it is the wrong count for a target that repeats. The falling product is only for a no-duplicate sample. Do not store `6**60` in a GDScript `int` (`6**25` already overflows 2^63−1; `4**27` still fits, `6**60` does not). Test in the log domain, or saturate: if that count would exceed 2^63−1, the debug strip shows `too large` and the win copy still prints `"just "` **and** the celebration, because any real guess count is under a seventh of that true value. Do not compare against a wrapped int. `~` playtest checks the pool (`N=6`, shuffled, length 60) and WHERE feedback, not a literal midpoint.

Alphabet offsets stay in `glyph_pool.gd`. Tests inject pool and target.

## Alternatives Considered

**One Wordle scene.** Rejected. It hides REPL knobs, and each corner becomes a fork.

**Jolt books or a real factory as the core.** Rejected. It delays `&`, and a physics pile adds luck. Jolt stays on and unused.

**Lattice first.** Rejected. The 3D rule is unreviewable until the ruler matches the REPL.

**One transport enum.** Simpler radios. Rejected: a single value cannot store `HAND` + `DECAY` or `BELT` + `COMBINER`. The allow-list is either one mode or a primary plus a modifier. This doc grows the modifier.

**Face-gated WHERE as the 3D puzzle.** No solver and no physics. Rejected: independent cells in a cube are a line with a viewport, and a face-only gate never grades the center. The `+1` axis rule is the correctness condition; slices are the skin. A positional clue is the hint that would make the neighborhood matter. WHERE does not substitute for it.

## Security & Privacy

Offline, no accounts. The transcript stores guesses and feedback, not the target, unless the player hits `!` or `label_gaps` is on and the shelf is showing. Loading `user://presets` accepts only `PuzzleRules`. Godot will otherwise instantiate a script embedded in a resource. No other security work belongs here.

## Observability

Debug strip: preset name, locate, primary, modifier, `N`, `L`, flags, `Guesses`, midpoint or `too large`. No metrics. File log off.

## Rollout Plan

Solo. A preset is the flag. Rollback is git. PR1 checks: `AAB` / `AAA` → HOWMANY 3; WHERE on and suppress on → ruler, hits, no count sentence; `posmod` so digit `0` is the last glyph; `"3"` repeats and `"03"` does not; celebration stacks on `"just "`; overflow shows `too large`. PR2 playtest: startup, one-glyph fill, `# @ $`, `&`, `~` (pool and WHERE, not a midpoint integer), and an index guess that uses `0`. Later skins are not on that path.

## Risks

| Risk | Sev. | Mitigation |
|---|---|---|
| Skins before a playable terminal | High | PR2 is the terminal. Later work fans out and does not block it. |
| "Fixing" `&` into Wordle | High | Preset file is `ampersand`. Consuming defaults off. Blurb uses `AAB` / `AAA`. |
| WHERE hiding WHICH feels broken | Med | Suppress is a knob, default on. Off means fall through. |
| `^` desyncs flag and secret | Med | Keep it. UI says "next roll." |
| Slices trivialize the lattice | Med | Preset starts them off. The `+1` rule still has one filling either way. |
| A second legal board | Med | The `+1` lattice is unique by construction. Jigsaw, positional clues, and exclusion stay off until a roll can refuse a non-unique signature. |
| A grid that is only a skin | Med | Jigsaw (≤ 4) and lattice (≤ 8) name clue neighborhoods. Silent cells do not. The slice drawing stays a skin. |
| Tension read as "only `T` pins can stay set" | High | Seated exact depths persist. `T` is only the gesture. |
| Digit `0` via GDScript `%` | Med | Specify `posmod`. One help line. |
| `6**60` wrapped in an `int` | High | Saturate. Strip says `too large`. |

## Key Decisions

- Core is pool + canonical map + the WHERE rule above. A skin draws and owns no rules and no hints. Feedback, `label_gaps`, positional clues, and exclusion are hints. `label_gaps` is a place export.
- Transport is a primary plus one modifier. No `CARRY`. Belt and tension force per-slot commit. Combiner is the only rewrite. Decay deletes.
- A correct pin stays seated. `T` counts the open gesture only. Release scores, reports, then clears it, so `T=2` can seat `L=5` in three gestures. A repeat `set_pin` on the same pin replaces the depth. Undo drops the last seated pin.
- Non-consuming match, three-space ruler, suppress default on with fall-through if off, repeat-after-index-map, `posmod`, alphabet caps, and `^` without reroll stay. `&` is `ampersand.tres`.
- The lattice preset is the unique `+1` filling of a rolled root on a 3×3×3, duplicates on. Duplicates off is a setup error. Its midpoint is `N**L`, not the falling product. `*` still floors `N` at 2 and `+` floors length at 1. Win is map equality. Facing includes the middle slice. v1 draw is flat slices. `show_all_slices` defaults false. The slice view is a skin.
- Positional clues are a hint mode. Line: previous and next (≤ 2). Jigsaw: orthogonal N/E/S/W (≤ 4). Lattice neighborhood: those plus diagonals (≤ 8). A socket such as a trapezoid on the north edge claims the facing edge of that neighbor. Sudoku-style exclusion (row, column, box) is the same family. None is a win condition. None ships until the roll is unique. The cube's six axis-neighbors are not the degree-8 neighborhood.
- `seq_len` matches the cell count. `face_gated` is lattice-only.
- Midpoint saturates past 2^63−1. `Guesses` increments before the comparison. Celebration stacks with `"just "`.
- Terminal first. Then the book, the lock, the belt, and the lattice can proceed independently of the intent log.
- `user://` loads only `PuzzleRules`. Jolt unused. `icon.svg.import` is a sidecar.

## PR Plan

After PR2, fan out. The intent log does not gate anything.

1. **Rules core.** `GameGodot/puzzles/glyph_pool.gd`, `puzzle_rules.gd`, `puzzle_session.gd`. Normalize order, WHERE rule, non-consuming counts, saturated midpoint, `seq_len` vs topology, `place(slot)` for a line, belt and tension calls error until their PR, injected target. Checks listed in Rollout. No scene. Leave the Python file alone. Depends on nothing.

2. **Schematic terminal.** `main.tscn`, `main.gd`, `views/metaphor_view.gd`, `terminal_view.gd`, `startup.tres`, `ampersand.tres`, `big_grid.tres`. Set `run/main_scene`. Chords write only the fields the REPL writes. Depends on 1. First playable.

3. **Toybox.** Radios for modes that exist, knobs, preset load/save, allow-list, debug strip. `user://presets` must be `PuzzleRules`. Depends on 2. Not a gate for 4–7.

4. **Book skin.** `RUMMAGE`, `HAND`, `label_gaps`, presets `librarian` and `library_unlabeled`, a rectangle pile. Depends on 2.

5. **Intent log.** Append the session calls. Do not replace the PR2 transcript. No binder UI. Depends on 1. Does not block 4, 6, or 7.

6. **Belt and tension.** Real FIFO and the seated-pin rule, release report, undo. `enqueue`, `set_pin`, `release_tension`, `undo_seated`. Lock and factory presets. Not relabeled columns. No combiner. Depends on 1 and 2, not on the lattice or the log.

7. **Lattice.** 3×3×3, root roll, `+1` edges, facing including the center slice, flat `Control` slices, `show_all_slices` false. Uses `place` from PR1. Depends on 2, not on 5 or 6. The slices are the skin. Positional clues, jigsaw adjacency, and exclusion are not in this PR.

## Open Questions

1. **Should `&` ever consume copies?** Default: no. A different preset later if you want that.
2. **Witness and card index?** Default: not in the build until you name the verb. Do not borrow `PATH` or `D`.
3. **Does one glyph fill the line?** Default: yes after the index map, and only for full-string. Per-slot place seats one cell.
4. **Any combiner preimage?** Default: yes. The slot glyph is the solution. Combiner is not in the seven PRs.
5. **May slices be turned on mid-puzzle?** Default: yes. The preset only sets the start.
6. **Keep the midpoint sentence?** Default: yes, including stacked `"just "` and the celebration, with `too large` past 2^63−1. It does not gate the reroll.
7. **Ship positional clues or exclusion with the lattice?** Default: no. The neighborhoods are specified (line ≤ 2, jigsaw ≤ 4, lattice ≤ 8, plus row/column/box exclusion). PR7 ships the `+1` filling and the slice skin. Annotations wait on a prover that can refuse a non-unique signature.

## References

- `Reference/glyphguesser.py` — rules oracle.
- `Reference/glyphguesser Py2.7.py` — old REPL, not the oracle.
- `GameGodot/project.godot`, `icon.svg`, `icon.svg.import` — 4.8 shell and editor sidecar.
- Puzzle mono-aspect, schematic view, toybox, subroutines: https://www.peripheralarbor.com/fledgeling/
- Learning vs repetition: https://x.com/dudecon/status/1862900885606506615
- Corners, not scope: Mastermind, Wordle, The Witness, numbered lock set-points, *Librarian: Tidy Up the Arcane Library!* Destination is adjacent only.
