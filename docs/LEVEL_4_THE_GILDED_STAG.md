# Level 4: The Gilded Stag (The Dark Forest)

**A Royal Feast · CS276 · Level owner: Vikram Kumar**
Godot 4.7 · GDScript · 2D · about two minutes of play

This document explains everything about Level 4: what the player does, why each part is designed the way it is, how it is built, how it is tested, and how it maps to the CS276 mark scheme. Someone who has never seen the level should be able to read this and understand it, build on it, or write about it.

![The glade with the well lit and the Gilded Stag circling](images/05_glade_lit.png)

---

## 1. The level in one paragraph

The King wants something legendary for his feast, and the legend lives in the Dark Forest: the **Gilded Stag**. The forest's Lantern-Keepers hang lanterns so the stag can find its way home. To call it, the chef rolls the Keepers' **crystal stones** along **moss grooves** with the spatula, bending the lantern light into the **moonwell**. Every roll is the same spatula flip the player learned in Levels 1-3. Every wrong guess sends stray light into the forest, and the forest **withers where it lands**. When the light reaches the well, the stag walks out, circles once and stands still. It trusts the chef, because the chef lit its way. Then the game gives you the choice: **swing the spatula, or lower it**.

## 2. Play it in thirty seconds

* **On its own:** open `scenes/tests/dark_forest_test.tscn` in Godot and press **F6**. Saving is switched off in this scene.
* **In the full game:** the region id is `dark_forest`. Any gate with `destination = "dark_forest"` takes the chef there (see section 12 for the Level 3 gate).

| Action | Input |
| --- | --- |
| Move | WASD |
| Roll a crystal stone | Stand behind it, aim at it, left-click (the normal spatula swing) |
| Talk / approach the stag | E |
| Undo the last roll | Z |
| Reset the stones of the area you're in | R |
| Reduced flashing on the beams | F |
| Choose at the stag | A / D or arrow keys, then E, Space or Enter (or click) |

**Solution.** Path: hit the stone south once. Glade, with no scars: Low stone east ×2, Corner stone south ×2, then Lantern stone north, last. Then choose.

---

## 3. The aim

The level has three aims, and every decision below serves at least one of them.

1. **Mechanical: pay off the game's one verb.** The flip has *moved* things (Level 1), *turned things over* (Level 2) and *set things off at a distance* (Level 3). In Level 4 one hit does all three, so the player feels mastery rather than learning something new.
2. **Narrative: make the harm personal.** Earlier levels hurt the world as a side effect. Here the solution is to win a sacred creature's trust, and the last act is a choice made with the same spatula.
3. **Assessment: meet every Ah-ha! requirement with evidence, not claims.** A solver proves the unique solution, the grooves rule out dead ends, and telemetry records playtests. One requirement is subverted on purpose: brute force is allowed, but it scars the forest.

## 4. Where Level 4 sits

| Level | Owner | The flip | The harm |
| --- | --- | --- | --- |
| 1 Farm | Duc | **Moves**: tip a slab one cell | The slab that plugs the sluice dries the farm |
| 2 Cave | Ari | **Turns over**: sun stones become moon (linked flips) | Finishing it brings the cave down |
| 3 Sea | Yash | **Acts at a distance**: slabs on pressure plates open seaweed walls | The reef suffers |
| **4 Forest** | **Vik** | **All three at once**: move, turn over, bend light that acts at a distance | Stray light scars the forest, then the stag |
| 5 Volcano | Sheli | The hardest puzzle; opened by `stag_killed` | The eruption and the bad ending |

**Story shape** (hero's journey / *Save the Cat!*, as the markers suggested): Levels 1-2 are "fun and games", Level 3 is the midpoint (the fisherman's warning), Level 4 is "bad guys close in" where the cost becomes personal, and Level 5 is the finale.

**Prototype feedback this level answers**

| The markers said | Level 4's answer |
| --- | --- |
| "They aren't really puzzles, more deductions" | 18 layouts, 1 solution, three bounces to plan backwards from the well |
| "One core mechanic the puzzles build on" | No new verb; the same spatula flip |
| "Combine mechanics you've accumulated" | One hit = L1 move + L2 turn-over + L3 effect at a distance |
| "Limit usage of the core mechanic" | Unlimited hits, but every wrong guess costs the forest a scar |
| "Red herrings" | The Lantern stone is the obvious first move and the wrong one. On the path, one roll too far scorches a sapling |
| "Ruin the environment as you go" | Scars: stray light withers the spot it lands on, for good |
| "Ludonarrative harmony / dissonance" | The kill uses the practised verb; the scar count is read back at the choice |
| "One ending first" | Kill leads to the bad ending; sparing costs progress and adds no new ending |
| "Watch the length; playtest" | The solver measures it; the playtest has a pass bar and telemetry (section 11) |

---

## 5. The rules (exactly as built)

All of this lives on one grid: Duc's `FlipBoard`, 30 × 24 cells of 32 px. No timers and no randomness, so the same inputs always give the same result.

**Pieces**
* **Lantern:** hangs in a Keeper tree and shines one beam in a fixed direction.
* **Crystal stone:** Duc's stone slab with a crystal face showing `/` or `\`.
* **Moss groove:** a line of 2-3 cells. Each stone lives in its own groove and can never leave it.
* **Moon tiles:** a checkerboard floor. Light tiles (x + y even) are etched `/`, dark tiles are etched `\`.
* **Targets:** the briar gate (path) and the moonwell (glade).
* **Blockers:** forest edge, trees, the well, the briar and the sapling all stop light.

**Rules, in order**
1. Hit a stone and it tips one cell **away from the chef**, but only along its groove. This is Duc's tip rule: you must stand directly behind it.
2. As it lands, the stone shows the face of **the tile it landed on**. Neighbouring tiles always differ, so every roll is a real flip, and the floor shows the result in advance.
3. After every landing (and every undo or reset) each beam is traced again from its lantern, cell by cell, turning 90° at each stone:

| Light travelling | hits `/` | hits `\` |
| --- | --- | --- |
| East → | north ↑ | south ↓ |
| West ← | south ↓ | north ↑ |
| North ↑ | east → | west ← |
| South ↓ | west ← | east → |

4. Wherever a beam stops (a bush, a tree, the sapling), that spot **withers**, unless it has already withered or it is where the light was shining when you arrived.
5. A beam that reaches its target solves that beat: the briar withers and opens, or the well lights gold.

**Scars, undo and hints**
* Scars are saved in `State.flags["l4_scars"]` and never heal: not by undo, not by reset, not by leaving.
* **Z** undoes the last roll (unless you're standing where the stone would go). **R** puts back the stones of the area you're standing in and returns you to its entrance. Neither removes scars.
* After 6 hits in the glade without solving, Wren's first hint appears; after 12, the second. Talking to Wren repeats the current hint.
* Once the well is lit, the glade stones freeze, so the solution can't be undone by accident.
* There is no fail state. Scars only record *how* you solved it.

---

## 6. Walkthrough

### The map

The whole level is one text grid in `data/levels/dark_forest.json`. Both the game and the solver read this file, so they can never disagree.

```
   0         1         2
   012345678901234567890123456789
 3 ###########f..m...############     f gate to Level 5   m Moon Spirit
 4 ###########.TT.TT.############     T tree trunk        L lantern
 5 ###########.LT.TT.############     W moonwell          w Wren
 6 ###########...W...############     B briar gate        p sapling
 7 ###########.......############     C chef start        g gate back
 8 ###########...TT..############
 9 ###########w......############     Stones (start → solved)
10 ################.#############       path_stone    (8,16) → (8,17)
11 ################.#############       lantern_stone (12,8) → (12,7)
12 ################.#############       low_stone     (15,7) → (17,7)
13 #######TT#######.#############       corner_stone  (17,4) → (17,6)
14 #######TL#######.#############
15 #####.....######.#############     Grooves
16 #####.....######.#############       path   (8,16) (8,17) (8,18)
17 #####.......B....#############       lantern (12,7) (12,8)
18 ####p.....####################       low    (15,7) (16,7) (17,7)
19 ######.#######################       corner (17,4) (17,5) (17,6)
20 ######.#######################
21 ######C#######################
22 ######g#######################
```

### Beat 1: Lantern Path (teach, about 20 s)

![Lantern Path at the start](images/01_path_start.png) ![After one hit the briar withers](images/02_path_open.png)

A lantern hangs in the tree above the room and shines south down column 8. The crystal stone sits in a three-cell groove *in that column* on a light tile, so it reads `/` and throws the light west into the bushes. That is where the light was shining when you arrived, so it leaves no scar.

* **One hit south** (stand north of the stone): it lands on a **dark tile**, reads `\`, and the light bends **east** into the briar gate. The briar withers and the way opens.
* **Roll one tile too far** (hit it again): it lands on a light tile, reads `/`, and the light drops **west into the sapling**. The sapling greys for good. This is the player's first scar.

With no tutorial text, the player learns that a hit moves the stone *and* turns it over, that the tile tells you which way it will face, that light bends at stones, and that stray light leaves scars.

### Beat 2: The Three Trees (puzzle, about 60 s)

![The glade at the start](images/03_glade_start.png)

A 7 × 7 glade between three great Keeper trees (from the reference art), with the moonwell in the middle. The lantern hangs in the left tree and shines south. There are three stones:

* **Lantern stone:** 2-cell groove, directly under the lantern.
* **Low stone:** 3-cell groove, the row below the well.
* **Corner stone:** 3-cell groove, the right-hand column.

At the start the light hits the Lantern stone and is thrown west into the forest edge. The trick is to **work backwards from the well**. No groove reaches the well's column, so light must arrive along the well's row. Only the Corner stone can send it there, so the Low stone must send light up to the Corner stone, and the Lantern stone must send light along to the Low stone.

> **Update after the second playtest:** the glade in the game now has five stones (a Ledge stone and a Tall stone were added) and takes 10 hits, so the 3-stone layout below is the original design. The current scar-free solution is in the README, and `tests/test_dark_forest.gd` plays it.

**The scar-free solution (5 hits)** (original 3-stone layout)

| Hit | Action | Result |
| --- | --- | --- |
| 1 | Low stone east | It reads `\`; the beam hasn't changed yet |
| 2 | Low stone east | End of its groove, light tile, reads `/` |
| 3 | Corner stone south | Nothing visible changes yet |
| 4 | Corner stone south | Level with the well, dark tile, reads `\` |
| 5 | Lantern stone north, **last** | Reads `\`: the light goes east → north → west → into the well. The beam only changed on this final hit, so there are no scars |

**The red herring.** The Lantern stone is closest and obviously important, so most players move it first. That sends light across the glade before the other stones are ready, and each new place it lands is scarred (up to 4).

![Moving the Lantern stone first: light goes astray and scars a Keeper tree](images/04_glade_astray.png)

### Beat 3: The Gilded Stag (choice, about 40 s)

When the well lights, the crystal turns gold, the stag walks one lap of the well along a `Path2D` leaving golden hoofprints, and stands still. The Moon Spirit speaks: one line if you left no scars, another that counts your scars in words ("two groves paid for it"). Approach the stag (E) or hit it with the spatula, and the choice opens. It has no timer, and the cursor starts on Swing.

![The choice](images/06_choice.png)

* **Swing the spatula:** a whack, then a cut to black. The stag is gone, the **Gilded Venison** is collected, `stag_killed` is set (Sheli's Level 5 reads it), and the Keepers' lanterns and beams go dark for good. Wren: *"The lanterns won't light any more."*
* **Lower the spatula:** *"Not today."* The stag leaves, `stag_spared` is set, and you go home empty-handed: the King's list stays incomplete and the gate to Emberfall Forge stays shut. Come back later and the stag is waiting, so you can choose again. Nothing ever locks.

![After the kill: the lanterns are dark](images/07_after_kill.png)

### How long does it take?

Measured with the solver on the game's own layout: the glade needs **5 hits**, each stone has **at most 3 places**, and a player hitting at random needs a median of about **13 hits**. At about 4-5 seconds per hit including walking, that's 25-60 s of play. Add the path (~20 s), dialogue (~25 s) and the choice (~15 s), and the level comes to **about 1:30-2:00**. This is an estimate until the playtest in section 11 confirms it.

---

## 7. Story and script

All lines are in `data/dialogues/story.json`, in the same "Name: line" style as Bram, Mira, Flint and Steward Quill.

| Character | Who they are |
| --- | --- |
| The chef | The player. Barely speaks, so the choice feels like the player's own |
| **Wren** (new) | A young Lantern-Keeper. Teaches the tile rule, warns about stray light, gives the two hints |
| **The Moon Spirit** (from Ari's Level 2) | The chef turned its sun stones to moon. It owes the chef, which gives its warning weight |
| **The Gilded Stag** (new) | Golden, older than the King's crown. Never speaks; it circles the well and waits |

| Key | When | Lines |
| --- | --- | --- |
| `wren` | First talk | Shh. You're on Keeper ground, chef. / We hang those lanterns so the Gilded Stag can find his way home. / Pale stones bend the light one way, dark stones the other. / Wherever stray light lands, the forest withers. Walk softly. |
| `wren_repeat` | Later talks | Pale stones bend the light one way, dark stones the other. Look at the tile before you roll. |
| `wren_hint_1` | After 6 glade hits | Start from the well, not the lantern. Which way must the light come in? |
| `wren_hint_2` | After 12 glade hits | The stone by my tree moves last. Move it early and the light goes astray. |
| `spirit_forest` | Before solving | You turned my stones to moon in the cave. I haven't forgotten. / The stag that drinks from this well is older than your King's crown. / Light his way and he will come to you. He trusts the light. |
| `spirit_solved_clean` | Well lit, 0 scars | You lit his way home, chef, and not one leaf was burned. He trusts you. |
| `spirit_solved_scarred` | Well lit, 1+ scars | You lit his way home, chef... and {groves} paid for it. / He trusts you anyway. He trusts the light. |
| `chef_kill` | After the kill | Chef: ...The King did ask for something legendary. |
| `chef_spare` | After sparing | Chef: Not today. / The Moon Spirit: Then he will remember you, chef. |
| `wren_after_kill`, `spirit_after_kill` | Afterwards | The lanterns won't light any more. / ...Go, chef. Your King is waiting for his feast. |

**Flags written:** `l4_briar_open`, `l4_well_lit`, `l4_scars` (list of `"x,y"`), `stag_killed`, `stag_spared`. **Ingredient:** `venison` (Gilded Venison).

---

## 8. Why it is the way it is

| We chose | Instead of | Because | Evidence / source |
| --- | --- | --- | --- |
| The same spatula flip, extended | A bow-and-arrow puzzle (original outline) | A new verb in level 4 of 5 has no build-up; combining known verbs feels like mastery | Marker feedback; Koster (2004) |
| Light bounced off stones | A stag that walks towards lit lanterns | A beam shows its whole path instantly, so the rule is visible (cf. Into the Breach's telegraphed moves) | Ah-ha! explicit mechanics |
| Stones locked to grooves | Free Sokoban-style pushing | Free pushing left **78%** of positions as dead ends (solver). Grooves make every move reversible | Solver; Sokoban (1982) |
| Moon tiles show each face | A hidden "parity" trick | On a grid a tile always gives the same face however you get there, so showing it is honest, and the challenge moves to planning | Grid parity; Stephen's Sausage Roll (2016) |
| Scars that last | A stamina bar or a cap on hits | Guessing has a cost but never fails you. The feedback asked for limited use *and* environmental harm. The group hasn't built stamina | Marker feedback; Sicart (2009) |
| The kill is a spatula hit, off-screen | A bow shot or a cutscene kill | Using the same verb means play and story agree, and the player can't blame a cutscene. Off-screen keeps the cosy tone and suits all ages | Hocking (2007); Spec Ops: The Line (2012) |
| A real "Lower the spatula" | A forced kill | A choice only means something if refusal is possible. Sparing costs progress, not a second ending | Undertale (2015); feedback |
| The Moon Spirit returns | A brand-new mentor | Pays off Level 2 and ties two members' levels together | Campbell (1949), the mentor |
| Teach → test → twist | One big puzzle | A safe one-hit lesson first gives implicit learning with no text | GMTK, "Super Mario 3D World's 4 Step Level Design" |
| Purple palette with 2D lights | Ninja Adventure tiles untinted | A sacred night forest needs its own mood; CanvasModulate + PointLight2D give it without new tile sets | Reference art; Godot 2D lighting |
| Solver + tests + telemetry | "We playtested and it felt fine" | The prototype feedback said claims were "stated, not argued" | Prototype feedback |

**References.** Campbell, J. (1949) *The Hero with a Thousand Faces*. Pantheon. · Hocking, C. (2007) 'Ludonarrative Dissonance in Bioshock', *Click Nothing*. · Koster, R. (2004) *A Theory of Fun for Game Design*. Paraglyph. · Sicart, M. (2009) *The Ethics of Computer Games*. MIT Press. · Snyder, B. (2005) *Save the Cat!*. Michael Wiese. · Swink, S. (2009) *Game Feel*. Morgan Kaufmann. · Brown, M. (2015) 'Super Mario 3D World's 4 Step Level Design', *Game Maker's Toolkit*. · Games: Sokoban (1982), The Talos Principle (2014), Undertale (2015), Stephen's Sausage Roll (2016), Spec Ops: The Line (2012), Into the Breach (2018).

---

## 9. Mark scheme map

### The game

| Criterion | Top-band wording (80-100) | Evidence in Level 4 | What could still lose marks |
| --- | --- | --- | --- |
| **Requirements 40%** | "All requirements satisfied and exceeded, or subverted in interesting ways… aligned perfectly with the publisher's key attributes" | See the Ah-ha! table below; brute force deliberately subverted into scars | The 2-minute length isn't playtested yet |
| **Ingenuity 20%** | "Excellent genre awareness and design thinking, addressing a concrete market gap in a novel and ambitious way" | Light-redirection puzzle + orientation puzzle + moral choice. The gap: puzzle games rarely judge *how* you solved something; here the method is recorded in the world and read back at the choice | Mirror/light puzzles are a known genre; the scars and the choice have to carry the originality |
| **Polish & accessibility 20%** | "Potentially publishable… polish and accessibility of the highest standards" | Coherent palette and real 2D lighting; juice (stone dust, beam flicker, gold well flare, hoofprints, wither sound); faces shown as **etched shapes**, not colour alone; no timers; undo, reset, two hints; reduced-flash toggle; focus marker on the choice | Art is generated pixel art, and the music and sound effects are reused from the existing game; no playtest data yet |
| **Technical 20%** | "Godot's strengths and features well-utilised; appropriate tools; code coherent, organised, documented" | Subclasses Duc's FlipBoard/FlipSlab rather than copying them; signals throughout; CanvasModulate, PointLight2D, Line2D, Path2D/PathFollow2D, AnimatedSprite2D, CPUParticles2D; data-driven layout shared with a Python solver; 72 headless checks | Depends on the team keeping the shared-file edits (section 12) |

**Ah-ha! attributes**

| Attribute | How it is met | Proof |
| --- | --- | --- |
| Determinism | Grid moves only; no timers or randomness; light re-traced after every landing | `test_determinism` |
| Explicit mechanics | Etched tiles show each stone's face in advance; the beam shows its full path at all times; grooves show where stones can go | Screenshots above |
| Unique solution | Exactly 1 of 18 glade layouts lights the well; exactly 1 of 3 path layouts opens the briar | `test_every_layout`, solver |
| Implicit learning | The one-hit path beat teaches the tile rule and scars with no text | Path beat |
| Brute-force prevention | **Subverted:** guessing works (median about 13 random hits) but every new stray beam leaves a scar that lasts and is counted aloud | `test_careless_order` (4 scars) vs `test_scar_free_solution` (0) |
| No soft locks | Every groove move can be reversed; solver finds 0 dead positions; Z and R; no fail state | Solver; `test_hints_and_reset` |
| Solutions documented | README section and section 2 here | README |

### Vik's individual report

| Criterion | How this level feeds it |
| --- | --- |
| **Justification 50%** | Section 8 is the outline: each decision, the rejected alternative and its source. Write each as claim → evidence → reference |
| **Insight 30%** | Three real technical problems: (1) the solver found 78% dead ends, which led to grooves; (2) the grid parity proof, which led to moon tiles; (3) a real-time chef on a turn-based puzzle, solved by re-tracing light on each landing signal (and counting the winning hit *before* the re-trace, a bug the tests caught) |
| **Clarity 20%** | Ready-made figures: the map, the screenshots, the marking-loop table, telemetry charts after playtesting |

---

## 10. How it is built

### Files

| File | What it does |
| --- | --- |
| `data/levels/dark_forest.json` | **The single source of truth**: map, trees, lanterns, stones, grooves, start and solved cells |
| `scenes/regions/dark_forest.tscn` | The level scene: darkness, terrain, board and stones, beams, well, briar, sapling, stag on its path, Wren, Moon Spirit, gates, choice UI, fade, telemetry |
| `scripts/regions/dark_forest.gd` | Runs the level: beats, scars, undo/reset, hints, the stag, the choice, dialogue keys, saving progress |
| `scripts/puzzles/moon_board.gd` | `MoonBoard extends FlipBoard`: loads the level file, adds the groove rule, traces light, `move_instant` for undo/reset |
| `scripts/puzzles/mirror_stone.gd` + `scenes/objects/mirror_stone.tscn` | Extends Duc's FlipSlab (same hit rules and tipping frames) with a crystal face, a `rolled` signal and landing dust |
| `scripts/puzzles/light_beam.gd` | `LightBeam`: draws a beam (two `Line2D`s) with small `PointLight2D`s along it; emits `traced(result)` |
| `scripts/world/forest_terrain.gd` | `ForestTerrain`: draws moon tiles, bushes and grooves, places trees, builds wall collisions from the map, draws scars, fades canopies over the chef |
| `scripts/actors/gilded_stag.gd` | The stag: one lap of the well on a `PathFollow2D`, hoofprints, then waits; E or a spatula hit asks for the choice |
| `scripts/interaction/forest_npc.gd` | Wren and the Moon Spirit; asks the level which story key fits right now |
| `scripts/ui/stag_choice.gd` | The choice panel (game theme; mouse, A/D/arrows, E/Space/Enter) |
| `scripts/world/telemetry.gd` | Playtest logger: writes `user://playtest_log.json` |
| `assets/level4/*.png` | Generated pixel art (tiles, bushes, tree, lanterns, faces, well, briar, sapling, scar, stag, Wren, venison) |
| `tools/moonpath_solver.py` | Reads the level file and proves every puzzle claim (`--check` fails if any claim breaks) |
| `tools/make_level4_art.py` | Regenerates the art from one palette |
| `tools/capture_level4.gd` | Takes the screenshots in this document |
| `tests/test_dark_forest.gd` | 12 headless test functions, 72 checks |

### How a hit flows through the code

```
Chef swings (player.gd)  ─►  MirrorStone.receive_hit (FlipSlab rules: stand behind, in range)
   ─►  MoonBoard.request_flip  (groove rule, frozen beats, then FlipBoard's checks)
   ─►  stone tips (Duc's animation)  ─►  MirrorStone.finish_flip
          ├─ emits rolled  ──────────────►  level: undo history, hit count, hints, telemetry
          └─ FlipBoard.finish_flip emits changed
                 ─►  LightBeam.refresh  (MoonBoard.trace)  ─►  emits traced(result)
                        ─►  level.on_traced:  lit? open briar / light well and call the stag
                                              else: new landing? add scar (saved in State.flags)
```

Why this shape: the stones, the board and the beams know nothing about the story. The level script is the only place that turns "light landed at (x,y)" into scars, gates, dialogue and flags. Duc's files are untouched, because everything Level 4 needs is added by subclassing.

### Draw order (z_index)

Floor −2 · grooves −1 · stones 0 · chef 5 · tree canopies 6 · scars 7 · beams 9 · lanterns and well crystal 9-10. Canopies fade to 45% when the chef walks under them. The canopy art only overhangs its trunk by a few pixels, so it never hides a stone or a groove; an earlier, bigger canopy did, and was cut down after the screenshots showed it.

---

## 11. Testing and proof

**Solver** (`python3 tools/moonpath_solver.py --check`), all 11 checks pass:
path has exactly 1 lit layout · one hit opens the briar · one roll too far scars the sapling · glade has 18 layouts · exactly 1 lights the well · the level file's stored solutions are the unique ones · fewest hits is 5 · no dead ends · a 5-hit order leaves no scars · moving the Lantern stone first leaves 4.

**Godot tests** (`godot --headless --path . --fixed-fps 60 --script tests/test_dark_forest.gd`): 72 checks, all passing. They play the level with **real mouse-aimed spatula swings**, like Duc's farm tests.

| Test | What it proves |
| --- | --- |
| `test_layout` | Board size, start cells, every face matches its tile, nothing lit or scarred at the start |
| `test_every_layout` | The game's own tracer agrees with the solver: 1 of 18 and 1 of 3 |
| `test_grooves_and_standing` | Stones can't leave or overrun their grooves; you must stand behind them |
| `test_lantern_path` | One hit opens the briar; one too far scars the sapling; undo moves the stone, not the scar |
| `test_scar_free_solution` | The 5-hit order lights the well with 0 scars; stones freeze; the stag laps, then waits |
| `test_careless_order` | Lantern stone first: still solved, but 4 scars, and the Moon Spirit says "four groves" |
| `test_hints_and_reset` | Hints at 6 and 12 hits; R puts stones back and returns the chef to the entrance |
| `test_determinism` | The same hits always give the same scars |
| `test_kill` | Solved state restored on return; the choice pauses the world and starts on Swing; the kill sets `stag_killed`, collects venison, darkens the lanterns, changes Wren's line |
| `test_spare` | Sparing sets `stag_spared`, no venison, list incomplete; coming back, the stag waits again |
| `test_hit_opens_choice` | A spatula hit on the stag opens the choice |
| `test_main_game` | Loaded through `main.tscn`: spawn, HUD region name, venison slot, save and load |

Duc's existing `test_tutorial_farm.gd` and `test_tutorial_farm_routes.gd` also pass (see section 12).

**Playtest protocol (still to run).** At least 5 players from outside the group, each playing Level 4 cold after a 30-second flip refresher. They think aloud; nobody helps; telemetry runs. One question at the end: *"Why did you swing or lower?"*
**Pass bar:** median time 2:00 or less · 4 of 5 finish within 2:30 using at most one hint · nobody resets more than twice · everyone can explain the tile rule afterwards.
**If it fails:** shorten the Corner stone's groove to 2 cells, starting at (17,5). The solver confirms this still has exactly 1 solution in 12 layouts and no dead ends, and the solution drops to 4 hits. Then bring Wren's first hint forward.

Telemetry saves each session to `user://playtest_log.json`: every hit, undo, reset, scar and hint with a timestamp, plus a summary (`hits`, `undos`, `resets`, `scars`, `hints`, `path_seconds`, `glade_seconds`, `choice`). It is off whenever saving is off (tests and the F6 test scene), so set `State.save_enabled = true` in the test scene for a logged playtest, or play through the main game.

---

## 12. Changes outside Level 4, and what the group needs to do

**Small edits to shared files (all needed for the venison and the new region):**

| File | Change |
| --- | --- |
| `scripts/world/state.gd` | `"venison"` added to `ITEMS`; "Gilded Venison" added to the pickup names; `"dark_forest"` added to the regions a save may load |
| `scripts/ui/hud.gd` | `"dark_forest": "The Dark Forest"` added to `REGION_NAMES` |
| `scenes/ui/hud.tscn` | A fifth ingredient slot (`Item4`) in the top bar and the title screen |
| `scripts/world/sound.gd` | The Dark Forest plays the cave music |
| `data/dialogues/story.json` | Level 4's dialogue keys appended |
| `data/quests/venison.tres` | New ingredient resource |
| `tests/test_tutorial_farm.gd` | **Duc's file:** three checks that hard-coded "4 ingredients" now use the ingredient list's length (`State.ITEMS.size()`). They test the same thing, and the farm tests pass |

**To agree or do:**
* **Everyone:** the Gilded Venison makes 5 ingredients, so the kitchen ending now needs it. That matches the design (sparing leaves the list incomplete), but it is a group decision.
* **Yash / whoever connects levels:** Level 3 has no exit yet. Add this node to `level_3_terrain.tscn` where its exit should be (the `interactable.gd` script is already loaded in most scenes):
  ```
  [node name="ToDarkForest" type="Node2D" parent="."]
  position = Vector2(<x>, <y>)
  script = ExtResource("<id of res://scripts/interaction/interactable.gd>")
  kind = "gate"
  display_name = "The Dark Forest"
  destination = "dark_forest"
  extra_reach = 6.0
  ```
* **Ari:** Level 4 brings back her Moon Spirit (same sprite, new lines).
* **Sheli:** Level 5 should read `State.flags.get("stag_killed")`. The forward gate in the glade goes to `volcano` and needs the venison.

## 13. Honest notes and limits

* **Not yet done:** the playtests (protocol and telemetry are ready) and the Level 3 → Level 4 gate (snippet above).
* **Art and audio:** all Level 4 art is generated pixel art made to match the concept scenes; music and sound effects reuse the game's existing files.
* **Differences from the design canvas:** hints come through Wren's toast and dialogue, because the merged build has no H-key hint system. Telemetry is a node inside the level rather than a project autoload, to avoid editing `project.godot`. Grooves are a `MoonBoard` rule, because `FlipBoard` has no per-stone allowed cells. One extra scar spot exists that the canvas didn't show: light escaping the glade entrance can land in the corridor south of it.
* **The 92/100** on the design canvas is a mark for the design on paper. The build now provides the evidence for Requirements and Technical. Polish and Ingenuity still depend on playtest results and final art/audio.
