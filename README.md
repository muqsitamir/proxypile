# ProxyPile

A VR study for the **Meta Quest 3S**, built with **Godot 4.7.2**. It compares **temporary** and **permanent** mini copies ("proxies") of objects that are out of reach, after Yang et al., *Permanent Proxies for Bimanual Selection and Manipulation in VR*.

The participant sits in a cartoon kitchen. The ingredients are on shelves about 5 m away. To cook, they point a controller at an ingredient and pull the trigger: a mini copy appears in their hand, and tipping it into a mini copy of the pot adds the real ingredient to the real pot. With **temporary** copies the copy vanishes after use. With **permanent** copies it stays floating where it was let go, so it can be grabbed again later.

**User study report:** [docs/ProxyPile_user_study.pdf](docs/ProxyPile_user_study.pdf) (setup, design, measures and results with 15 participants).

## Quick start

There are three ways to try the project. The first is the easiest.

### 1. Play it on a Quest (about 5 minutes)

You need a Meta Quest 3 or 3S with **Developer Mode** turned on (Meta Horizon phone app → Devices → Headset settings → Developer Mode), a USB-C cable, and the app file **[`apk/ProxyPile.apk`](apk/ProxyPile.apk)** (version 0.17.0; on GitHub, open it and click **Download raw file**). You don't need to build anything.

1. Install **Meta Quest Developer Hub** on your computer (free from Meta's developer website, for Mac and Windows) and sign in.
2. Connect the headset with the cable. Put it on and choose **Allow** when it asks about USB debugging.
3. In Developer Hub, drag `ProxyPile.apk` onto the headset under **Device Manager → Apps**.

   *Or, from a terminal with Android platform-tools installed:*

   ```bash
   adb install -r ProxyPile.apk
   ```

4. In the headset, open **Library → Unknown Sources → ProxyPile**. Sit down, face forward, and hold both controllers.

**How to play**

| On the start card | |
| --- | --- |
| **A** | short tutorial (2 practice dishes, about 2 minutes) |
| **B** | full trial (4 dishes, about 5–10 minutes, with a few questions after each dish) |
| **X** (left controller) | switch between right- and left-handed |

In each step:
1. With your **other hand** (left, if right-handed), point at the pot and **hold the trigger**. A mini pot appears in that hand.
2. Read the next ingredient on the **chalkboard** on the left.
3. With your **main hand**, point at that ingredient on the shelf and **pull the trigger**. A mini copy appears in your hand.
4. Tip it into the **outline** on the mini pot. When the copy turns blue, it pours by itself.

With permanent copies, a copy you let go of keeps floating. Touch it or point at it to reuse it. After each dish in the full trial, answer the questions by pointing at an answer and pulling the trigger.

Each run is saved on the headset. To copy the logs to a Mac, connect the headset and run `tools/pull_logs.sh` from the project folder.

### 2. Look at it without a headset

1. Download **Godot 4.7.2** (standard version, not .NET) from [godotengine.org/download/archive](https://godotengine.org/download/archive/).
2. Open Godot, click **Import**, and choose `project.godot` in this folder.
3. Double-click **`scenes/kitchen.tscn`** in the FileSystem panel. The whole kitchen shows in the 3D view, and you can fly around it with the right mouse button and W/A/S/D.

The game itself needs a headset: on a computer it opens, but the controllers do nothing.

To check that the logic works, run the automatic self-test. It cooks all four dishes with simulated controllers and should end with `KITCHEN SELFTEST PASSED (0 failures)`. From this folder on a Mac, first import the project once (opening it in the Godot editor does the same):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
```

Then run the test:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --xr-mode off --script res://tools/kitchen_selftest.gd
```

### 3. Build and install it yourself

This needs the Android tools, so it takes longer to set up the first time.

1. Install Godot 4.7.2 (as in option 2) and, in Godot, **Editor → Manage Export Templates → Download and Install**.
2. Install **JDK 17** (for example [Temurin 17](https://adoptium.net/temurin/releases/?version=17)) and **Android Studio**, which brings the Android SDK.
3. In Godot, **Editor → Editor Settings → Export → Android**: set the Java SDK path and the Android SDK path (on a Mac usually `~/Library/Android/sdk`).
4. **Project → Install Android Build Template**.
5. Connect the Quest as in option 1, then **Project → Export → Meta Quest 3S → Export Project** to make `ProxyPile.apk`, and install it as in option 1. You can also click the **Remote Deploy** button (top right of the editor) to build, install and start it in one go.

On a Mac, `tools/deploy.sh` does step 5 from a terminal (it expects Godot at `Godot.app` in this folder, or set `GODOT=/path/to/Godot`).

## Kitchen pilot (current start scene, in detail)

The app now starts in `scenes/kitchen.tscn`, a short pilot of temporary (T) vs permanent (P) mini copies. The full study and its tutorial (`scenes/main.tscn`) are unchanged; set `run/main_scene` back to it in `project.godot` to run the study.

The participant sits in a bright kitchen. A steel stock pot simmers on a cooking island 2 m ahead. Open pantry shelves on the back wall, about 5.1 m away, always hold the same 10 items in 2 rows of 5: spaghetti box, lemon, red onion, basil plant, salt shaker (top); cheese wedge, olive oil, pepper mill, tomato sauce jar, chicken drumstick (bottom). Each item has its own colour family and its own silhouette (blue box with spaghetti poking out, yellow lemon, purple onion, green plant, white shaker, orange wedge, tall dark-green bottle, black mill, red jar topped with a tomato, pink drumstick), so its mini copy is recognisable at a glance. Item mini copies are nearly solid (95%) rather than see-through for the same reason. Every step adds one item to the pot:

1. Non-preferred hand: point at the pot and hold the trigger. A mini pot appears in that hand.
2. Read the step on the chalkboard on the left and find that item in the pantry.
3. Preferred hand: point at it and press the trigger. A mini copy appears at once.
4. Tip it into the outline on the mini pot. The outline is always on the preferred hand's side of the pot (right side for right-handers, left side for left-handers), with the item tipped toward the centre and its front facing you. The real item follows. When the copy turns blue it pours in by itself after a quarter of a second (`KitchenLab.AUTO_POUR_S`); no need to let go. After use, a temporary copy vanishes. A permanent copy stays in your hand (its halo turns cyan: it no longer moves the real item), so you can move it out of the way and let go wherever it suits; it then floats there.

**Selection cost.** Taking an item from the pantry takes real aim, so temporary copies are not free: the ray must hit the item's actual shape, not just its bounding box (`KitchenLab.EXACT_SHAPE_HIT`; `PantryItem.shape_hit_local` tests the item's own triangles after the box test), so the empty space round a lemon, an onion, a drumstick or a bottle neck does not count, and there is no near-miss margin around it (`KitchenLab.ASSIST_RADIUS_M` = 0; it was 13 cm), and the pantry stands about 5.1 m away (the room was deepened twice by 0.4 m for this; from the seat the items span about 2 to 4 degrees, logged per step as `target_span_deg`). Selection is instant once aimed; there is no timed hold. Every trigger press that takes nothing is logged as an empty click, with how far off the target the ray was. Grabbing a floating permanent copy (by touch or by pointing) and grabbing the pot are unchanged. Both values are in the log's `meta`. Steps poured in automatically carry `auto_pour: true`; `misses` now counts letting go of the right item before it reached the outline.

Nothing is highlighted in advance. The ray only draws a white outline on whatever it points at, and the outline on the pot appears only once the right item is in hand. A wrong item gets a message ("That's the lemon. This step needs the salt."). The chalkboard ticks off each step as it is done.

**Menu.** The app opens on a menu card: **A** starts the tutorial, **B** starts a trial, **X** (left controller) switches the main hand.

**Tutorial.** Two short practice dishes: 2 steps with temporary copies (salt, spaghetti), then 3 with permanent copies (basil, cheese, basil), so the participant grabs a floating copy once. Then back to the menu.

**Trial.** Four dishes, one per condition: temporary/permanent x easy/hard. Easy dishes are 8 steps over 5 of the 10 items; hard dishes are 15 steps over all 10 (about 1.5 uses per item), so a permanent copy can save the trip back to the pantry. To remove order and recipe bias, each trial picks a random seed and: runs the four conditions in a random order; gives each technique one of the two recipes per clutter level at random (each pair is a recipe and its mirror image: Tomato Pasta / Lemon Herb Chicken for easy, Chicken Pasta Supreme / Creamy Lemon Pasta for hard); and shuffles each recipe's steps (never the same item twice in a row). The seed and the resulting order are saved in the log, so a run can be reproduced with `KitchenData.trial_plan(seed)`. Copies are cleared between dishes; finished plates fly to the serving counter on the right.

Controls: **A** continues on the cards.

**Foveated rendering is off (since 0.16.0).** With OpenXR foveation on (level 3, dynamic or not), the headset view collapsed to one flat colour (warm grey, or brown looking down) once mini copies were made, while the app kept running at 90 fps. Tested unattended on the Quest 3S with `scripts/pilot/hitch_test.gd`: copies with foveation on gave flat frames in 25–30 of 30 screenshots, with it off 0 of 30, at the same frame rate. Keep `openxr/foveation_level=0`.

**Chef Ratatouille (since 0.17.0).** A chef rat on a crate beside the recipe board (`scripts/kitchen/chef_rat.gd`). He points his spoon at the board and now and then says a joke in a speech bubble: a random one every 20–32 s, plus lines when a dish starts, is served, a pour misses (at most every 25 s), the questions come up and the trial ends. He gives no instructions; the board and card are unchanged. Each line is logged as a `chef_says` event with its text and time. Set `chef.chatty = false` in `KitchenLab` to keep him silent.

**Questions in the headset (since 0.17.0).** In a trial, after every dish the six workload scales of the 7-point paper form come up one at a time on a panel (`scripts/kitchen/kitchen_survey.gd`); after the last dish come the three preference questions. Point either controller at an answer and pull the trigger; "Back" returns to the previous question. Answers go into the run's JSON (`survey` in each part, `preferences` at the top) and into `_survey.csv` (one row per question: value 1–7 left to right, label, seconds on the question, times changed). The tutorial asks nothing. The "Why?" box stays on paper. `ASK_IN_VR` in `kitchen_lab.gd` turns it off. Desktop previews: `tools/shot.tscn` with `setup=chef`, `setup=survey` or `setup=survey:end`.

**Hitch test (diagnostics).** If `user://hitch_test.json` exists (e.g. `{"stall_ms": 300, "period_s": 2.0, "copies": true, "foveation": 3, "dynamic": true}`), the kitchen makes and removes a pot copy in front of the camera every period, optionally blocking the main thread for `stall_ms` and overriding foveation, and logs each cycle to the probe file. Delete the file for normal runs.

**Render probe (diagnostics).** While the kitchen runs, `scripts/pilot/render_probe.gd` writes `user://pilot_logs/probe_<time>.txt`, flushed line by line: every engine error and warning, every proxy event except hover, objects with a non-finite or zero-scale transform, small objects whose bounds contain the camera, very large objects, and a heartbeat every 5 s, each tagged with the lab's state, dish, step and target. It is there to catch the fault where the headset view turns one flat colour mid-run.

**Kitchen logs.** Each run (tutorial or trial) writes three files to `user://pilot_logs/` (on the Quest the app's private storage; `tools/pull_logs.sh` copies them to `sessions_from_quest/pilot_logs/`):

| File | Contents |
| --- | --- |
| `kitchen_<time>_<kind>.json` | app version, device, start time, the pour tolerance and selection settings, the seed and dish order, then per dish: every event, one record per step and a summary |
| `kitchen_<time>_<kind>_steps.csv` | the step records as a table, one row per step (columns below) |
| `kitchen_<time>_<kind>_poses.csv` | 30 Hz while a step runs: head, both controllers, the real target item, the held mini copy and the mini pot (position + quaternion), long format, tagged `run:dish:step` |

Events (with time, hand, path, and the dish, step and target they happened in): `hover, select, create, grab, release, destroy, fly_to_hand` (from ProxyManager), `wrong_hand` (trigger pressed while pointing at the other hand's object), `empty_click` (trigger pressed on nothing; `target_deg` = angle between the ray and the target), and `fishbowl`.

Per step: `run, position, technique, clutter, dish, step, item, reuse` (2nd+ use of the item in the dish), `time_s` (step start to pour), `selected_s` (until the right item's copy first moved it), `manip_s` (`time_s - selected_s`), `first_hover_s` (until the ray first touched the target), `target_path` (how the target was last taken: `create`, `parked_ray`, `touch`), `far_selections` (copies created by pointing), `parked_ray_grabs`, `touch_grabs`, `target_grabs`, `pot_grabs`, `wrong_grabs` (wrong item taken), `empty_clicks` and `empty_click_deg_mean`, `pot_empty_clicks` (other hand), `wrong_hand`, `misses` (right item let go before the outline), `auto_pour`, `pos_error_mm`, `angle_error_deg`, `copies_standing` (floating copies at step start), `target_had_copy`, `pot_had_copy`, `shelf_distance_m` and `target_span_deg` (head to target at step start), `tracking_lost_s`, `fps_mean`, `fps_min`, `fish_clicks`. A summary per dish adds these up and splits time and selection time into first-use and reuse steps.

**Editing the kitchen in Godot.** Open `scenes/kitchen.tscn`: the whole kitchen shows in the 3D view. The things that matter for the study are nodes you can select and move:

- `Island`: the cooking island; its child `Pot` (the anchor) moves with it.
- `Pantry`: the shelves; its 10 children are the items. Drag an item to move it, or change its `item_id` in the Inspector to swap what stands there. Where an item stands in the scene is its home in the game.
- `RecipeBoard`: the chalkboard (keep it turned toward the seat; the legs follow it to the floor).
- `ServingCounter`: where finished plates land.
- `Kitchen`: the room shell (walls, floor, side counters, fridge, window), merged into two meshes for speed on the Quest; change it in `kitchen_room.gd`.
- `Critters`: cute touches round the edges of the room (`kitchen_critters.gd`): a mouse hole in the right wall whose mouse peeks out now and then and whenever a dish is served, a bluebird that lives on the window sill (it hops, pecks, looks round and flutters over the herb pots to another stretch of sill; it never leaves), sunlight and dust motes on the floor under the window, two macrame hanging plants that sway, a round braided rug, a goldfish bowl on a little side table (the fish swims laps and bubbles rise; point at the bowl with either hand and press the trigger and the fish darts round in a panic until the ray leaves the bowl) and a smiling sunflower in a polka-dot pot that nods in the back-left corner. Preview them with `setup=critters`. Nothing here blocks a sightline.
- `Decor`: the cosy layer (`kitchen_decor.gd`): beadboard lower walls, a subtle wallpaper pattern, bunting and fairy lights across the ceiling, the glowing "mini kitchen" sign, the door, a cookbook shelf, a sleeping cat (it wakes with a wiggle and a heart when a dish is served), the wall clock's hands (they show the headset's real local time, with a ticking second hand) and clouds drifting past the window.

There are no real lights or shadows (the Quest renders the kitchen with ambient and directional light only). Instead, every furniture piece can add soft glows (`halo()`, e.g. round the pendant lamps and a warm pool of lamplight on the island) and soft contact shadows (`shadow()`, under furniture, plants and the cat) from `kitchen_piece.gd`; shelf items and plates get their own shadows at run time, which fade while an item is away from its spot. The controllers are drawn as small rounded grips with a tracking ring (teal left, coral right) instead of boxes. Floor-to-wall and wall-to-ceiling corners get a soft shade (`edge_shade()`), text uses multichannel distance-field fonts so it stays crisp at a distance in the headset (`gui/theme/default_font_multichannel_signed_distance_field`), cards pop in gently, and the ray's end dot sits exactly where it meets a pantry item.
- `Posters/*`: seven framed posters (`kitchen_poster.gd`); pick the `design` and `width` in the Inspector and drag them around. The art is drawn in code, so there are no image files. Rule: no posters on the pantry wall, and no pictures of the 10 ingredients anywhere, so nothing competes with the shelf during the search.

**Feedback.** Every condition gets the same feedback, none of it about speed: a pop when a copy appears, a soft bonk for a wrong item, a whoosh when an item let go too early flies back to the shelf, a glug or sizzle while pouring, then a "ding" that climbs a little tune step by step with a word of praise above the pot (kept low, below the line of sight to the shelf, so it never covers the next item). A finished dish gets a bell, a chime, confetti and a "SERVED!" banner; its plate flies to the serving counter and stamps its order ticket on the rail ("ORDERS", one ticket per dish of the run). In the background, the pot simmers and a bird chirps now and then (and sings now and then on the sill); the mouse squeaks and the cat mews when a dish is served. All sounds are generated in code (`lab_sounds.gd`); effects are in `kitchen_fx.gd`.

After moving things, run the self-test: it checks that nothing blocks the view of the pot, the items or the board, that every pour spot is reachable, and that the temporary and permanent dishes still face similar distances (the mirroring relies on the pantry's 2 x 5 layout in `KitchenData.GRID`).

Code: `scripts/kitchen/` (`kitchen_lab.gd` runs the pilot and is the world for `ProxyManager`; `kitchen_data.gd` holds the items, dishes and pour spots; `cook_pot.gd`, `pantry_item.gd`, `kitchen_poster.gd`, `kitchen_fx.gd`; the furniture pieces `kitchen_room.gd`, `kitchen_island.gd`, `kitchen_pantry.gd`, `recipe_board.gd`, `serving_counter.gd` and `kitchen_decor.gd` share `kitchen_piece.gd` and are `@tool` scripts, so they draw in the editor; `kitchen_main.gd`) and `scripts/pilot/` (`pilot_log.gd`, `lab_sounds.gd`, `debug_flags.gd`). Self-test: `Godot --headless --path . --xr-mode off --script res://tools/kitchen_selftest.gd`.

The kitchen uses no point lights (`OmniLight3D`): on the Quest they turned the whole view a flat dark colour after a short while. To switch effects off on the headset without a rebuild, write `{"off": ["steam", "particles", "bubbles", "specular"]}` (any subset) to the app's `files/debug_flags.json` with `adb shell run-as org.proxypile.app` and restart the app.

## Earlier study: brick building (`scenes/main.tscn`, not in use)

Before the kitchen pilot, the project ran a brick-building study. Its code and scenes are still here and its self-test still passes, but the app no longer starts it. The rest of this section and the "Running a brick-study session" section describe it.

AR/VR research project for the **Meta Quest 3S**, built with **Godot 4.7** (tested with Godot 4.7.2 .NET; GDScript only, Mobile renderer, OpenXR).

The participant sits in a furnished 20 × 20 m maker loft (timber floor, daylight windows on the left, lounge, workbench and storage around the edges). A build table 3 m straight ahead holds an empty 16 × 16 stud baseplate. A parts shelf 5 m away, 20° to the right of the table, holds 12 loose bricks. Everything is out of reach, so the participant works through **proxies**. They point a ray at a far object and pull the trigger (the index-finger button), and a 0.6× copy appears in their hand. While a brick proxy is held and a baseplate proxy exists, the real brick follows the brick proxy's pose relative to the baseplate proxy:

```
real_brick = baseplate * (baseplate_proxy⁻¹ * brick_proxy)
```

The shelf holds exactly one piece of each shape. Seven rectangular footprints (1×1 through 1×4 and 2×2 through 2×4) share the shelf with a T, an L, a three-stud corner, a Z and a U. Colour is a secondary cue. Each trial builds a named 3D model, such as a rocket, robot or castle, stacked up to nine bricks high, in **two parts**: part 1 builds the base using each working-set brick once, and part 2 finishes the model with the same bricks again, so every brick has to be reselected (a parked permanent proxy can be reused; a temporary one must be recreated). On a successful release the brick snaps into place on both baseplates. The supply brick returns to the shelf for reuse. Placed bricks move with the baseplate.

Two proxy techniques are compared:
- **Temporary (T)**: a proxy fades out (0.15 s) when released.
- **Permanent (P)**: a released proxy parks at its release position and rotation with a cyan halo. It keeps that pose across steps. It can be regrabbed by touch (6 cm) or by ray, and ray-selecting an object that already has a proxy flies that proxy back to the hand. Moving the handheld baseplate carries the attached brick with it. The attached brick is part of the build and has no pickup interaction. The reusable cyan proxy floats at the original release pose until picked up again. Proxies and the assembly reset between trials or on restart.

These are crossed with two working-set sizes: **Low** (3 distinct bricks, 6 placements) and **High** (9 distinct bricks, 18 placements). Every working-set brick is requested once in part 1 before part 2 reuses it. All 12 shelf bricks are present in both. The larger working set gives more permanent proxies a chance to accumulate near the participant.

## Running a brick-study session

1. Put the headset on the participant, who is seated, facing the table. Launch **ProxyPile** (Library → Unknown Sources).
2. **Start screen** (experimenter, with the controllers). Choose **Participant** with the thumbstick and **A**.
   - **Thumbstick left/right** changes the participant number. The group is derived from it: P01 = A, P02 = B, P03 = C, P04 = D, then repeating.
   - **B** toggles the preferred hand.
   - **A** opens name entry. Move around the keyboard with either thumbstick, select characters with **A**, and delete with **B**. Select **Done** to return to setup. A physical keyboard can also type the name when the keyboard panel is open. **X** reopens name entry.
   - Once the name is set, **A** starts the session. This also recenters, so the participant should look straight ahead at the table when you press it.
3. The session runs by itself. Each proxy block runs in this order:
   - a **tutorial** (2 bricks, step-by-step prompts, not logged), finished with **A**
   - **one practice build** (6 placements, logged with `practice = 1`)
   - the block's two timed cells (6 Low trials × 6 steps, 2 High trials × 18 steps)
   - after each cell: "Take off the headset for a short questionnaire". The scene dims, and **A** continues.
4. Before every trial: "Press A when ready". The clock starts on that press. During timed trials, the status panel above the table shows elapsed time until the final placement.
5. In each step, the goal is a bright pulsing white ghost with a white outline and a thin vertical guide beam. The same ghost appears on the baseplate proxy. A thin line from the real brick to the ghost turns from grey to blue as it gets close. In the tutorial and practice only, a live `mm / °` readout floats above the baseplate. The baseplate glows **yellow**, the target brick has a **red** halo. The brick halo turns **blue** inside the acceptance zone (< 20 mm and < 20°). Releasing inside the zone snaps the brick into the assembly and confirms the placement with a click and haptics. The next ghost appears after 0.5 s. A release outside the zone lets the participant retry the same placement.

Everyone completes the same four conditions. The participant number assigns the order so that practice or fatigue is less likely to favour one technique or working-set size. The vertical bar separates the two proxy blocks.

| Group | Participant numbers | Order |
| --- | --- | --- |
| A | P01, P05, P09, … | T-Low, T-High \| P-High, P-Low |
| B | P02, P06, P10, … | T-High, T-Low \| P-Low, P-High |
| C | P03, P07, P11, … | P-Low, P-High \| T-High, T-Low |
| D | P04, P08, P12, … | P-High, P-Low \| T-Low, T-High |

Each participant assembles 20 different models across the two tutorials, two practice builds and 16 timed trials. The tutorials build a small two-part model with 2 bricks (a Totem in T, a Footbridge in P). The remaining models are assigned in matched pairs: the same brick is requested at every step and in the same part, and the two models have different shapes. Every model is drawn layer by layer in `tools/generate_trials.gd`; the generator and the self-test check that each brick rests on the plate or an earlier brick, never overlaps or slides under one, and that part 2 reuses exactly the part 1 bricks. Participants 1–4 and 5–8 receive the opposite pattern-to-technique assignments within each order group. This eight-participant cycle repeats. The trial's pattern name and build version are recorded in the rolling results.

Trial order within a cell is shuffled with a seed from the participant number. The trial contents come from `data/trials.json`.

### Test mode

Choose **Test** at launch. No participant details are needed and no session files are written. The picker covers both tutorials, both practice builds, all timed trials in the four conditions, the questionnaire breaks, and the completion screen.

- **Thumbstick left/right** changes the scenario type. **Up/down** picks a trial or break when there are several choices.
- **A** loads the scenario. For a trial, press **A** again when ready, just as a participant would.
- **X** reopens the picker from any test scenario. From the picker, **X** resumes the current scenario, **A** switches to the selected one, and **B** returns to the launch screen.

### Experimenter menu (hidden)

Hold **both thumbstick clicks for 2 s**. The trial clock stops while the menu is open. Use either thumbstick up/down to move, **A** to select, and **B** to close.

- Pause / Resume (the trial clock stops)
- Restart trial
- Skip trial
- Switch to passthrough / VR. Passthrough hides the room shell and keeps the table, shelf and bricks. It falls back to VR if passthrough is unsupported.
- Switch to hands / controllers
- Tolerance: cycles the acceptance zone through 20 → 30 → 40 (mm and deg) for piloting. The default is 20. The active value is logged in `session.json` (with every change) and in `steps.csv`.
- Close

The menu always reads the controllers, so in hand-tracking mode the experimenter picks up a controller to use it.

### Input

| | Controllers | Hands |
| --- | --- | --- |
| Ray | controller aim pose | from the palm toward the index finger's proximal joint |
| Select / grab | trigger, the index-finger button (press 0.6 / release 0.4); the side grip button is unused | thumb tip to index tip < 2 cm (release > 3 cm) |
| Confirm | A | A, or a left-hand pinch held 1 s |

The non-preferred hand's ray selects the baseplate; the preferred hand's ray selects bricks. Direct hits on a brick’s oriented bounding box take priority. A shelf near miss selects the nearest angular centre within a 7.3 cm allowance, one third of the 22 cm slot spacing (about 0.84° at 5 m). Both techniques use this rule. Parked brick proxies support direct ray hits and touch. Baseplate aim assistance is 3°.

### Shelf target size

From the nominal seated eye position (1.20 m high), the 12 shelf bricks' pick boxes span **0.54° to 1.26°** at eye-to-centre distances of **4.98 m to 5.04 m**. Angular span is the largest angle between rays from the eye to two corners of the brick's pick box. The self-test checks that no decor blocks the line of sight to any shelf brick from a range of seated head positions. The paper counts a selection as hard when the object appears small (< 8°), is occluded, or is far (≥ 10 m); every shelf target meets the small-angle criterion, while the shelf was moved from 11 m to 5 m (build 0.6.0) to make aiming practical, so the distance criterion no longer applies. [Yang et al., §3](https://www.cs.columbia.edu/~benyang/pdf/yang2025-permanent-proxies.pdf)

## Logs

Each session writes one folder `sessions/<name>_<PID>_<yyyymmdd-hhmmss>/`, flushed after every trial. The folder uses a filename-safe form of the name. The numeric ID still drives counterbalancing and appears in the study CSVs.

| File | Contents |
| --- | --- |
| `results.json` | Rolling results for comparison and reporting. Includes session metadata, a `trials` array with one entry per finished or abandoned attempt, and per-step timings, errors, and proxy metrics. After an app pause, `in_progress` can contain the active attempt and its completed steps. |
| `session.json` | participant ID and name, group, build version, date, handedness, input mode, display mode, device, thresholds, and every mode change |
| `events.csv` | `t, trial_t, trial, step, practice, event, object, hand, path, attempt`. Events: `hover, select, create, grab, release, destroy, fly_to_hand, wrong_grab` (ray pick of the wrong brick), `nontarget_touch` (touch grab of another parked proxy), `step_done`, `tracking_lost, tracking_back`, plus `trial_start, trial_end, trial_abort, trial_restart, trial_skip, pause, resume` |
| `steps.csv` | one row per completed step: step, selection and manipulation time, wrong grabs (= wrong selections + non-target touches), regrabs, proxies created, proxies standing, distance error (mm), angular error (deg), practice flag, input and display mode, plus: `attempt` (1, +1 per restart), `use` (1 = first use of the brick in the trial, 2 = reselection), `target_path` (`create`, `fly_to_hand` from the shelf, `parked_ray`, `touch` or `held`), `wrong_selections`, `nontarget_touches`, `outside_releases` (target released outside the zone), `tracking_lost_s` (head or either hand untracked), `fps_mean`, `fps_min`, and `trial_completed` (0 for steps of a restarted, skipped or cut-off trial: drop these in analysis) |
| `tutorial.csv` | diagnostics only, not study data: about 2 rows per second during the tutorial (stage, which hand holds which proxy, live and closest distance/angle errors) plus every tutorial proxy event |
| `poses.csv` | 30 Hz while a step runs: head, both hands, every proxy (position + quaternion), long format |

Build 0.4.0 records `shelf_distance_m` and `shelf_pick_span_deg` in each completed step (JSON and CSV). These measure the distance to the shelf target centre and angular diameter of its physical pick box from the headset at step start, including when a participant later picks up a nearby proxy. From build 0.4.1, the session also records the shelf aiming allowance in `shelf_assist_radius_m`. Only build 0.4.0 supported the historical `plate_ray` and `plate_touch` paths.

The app replaces `results.json` after every trial attempt, using a temporary file so an interrupted write leaves the previous checkpoint available. For timed-trial comparisons, use entries in `trials` with `completed = true` and `practice = false`.

On the Quest the app automatically saves results under `user://sessions` (`/data/user/<id>/org.proxypile.app/files/sessions`). Each headset profile is a separate Android user with its own copy of the app and its own logs: the owner profile is user 0, a second profile is e.g. user 10 (`adb shell pm list users`). To transfer the saved files from a connected Quest debug build, run this command manually on your Mac from the project folder.

```bash
tools/pull_logs.sh
```

This copies everything into `sessions_from_quest/sessions/` (study) and `sessions_from_quest/pilot_logs/` (kitchen pilot), both git-ignored. Look for `<name>_<PID>_<yyyymmdd-hhmmss>/results.json` inside that directory. The script pulls from the profile that is active now (`adb shell am get-current-user`); for another profile run `QUEST_USER=10 tools/pull_logs.sh`. It uses `adb exec-out run-as org.proxypile.app --user <id> tar c -C files sessions`, so it needs a **debug** build, which is what `tools/deploy.sh` installs. When a participant session starts, the app prints its log path.

```bash
adb logcat -s godot:* | grep "ProxyPile: logging to"
```

Definitions:
- **selection time**: step start until the target's brick proxy is held while a baseplate proxy exists (held, or parked in P mode).
- **manipulation time**: step time minus selection time.
- **wrong grab**: grabbing a proxy of a non-target brick.
- **regrab**: grabbing the target or baseplate proxy again within the same step.
- **angular error**: the smallest error over the brick's symmetric turns about its own up axis (quarter turns for squares, half turns for rectangular bars and Z, full turns for T, L, Corner and U). `angle_raw_deg` holds the unsymmetrised error.
- **wrong_hand** event: trigger pressed while pointing at an object that belongs to the other hand. The participant sees a 3 s hint.

## Code map

| Path | Purpose |
| --- | --- |
| `scripts/config.gd` | **All study constants**: acceptance zone, scale, layout, proxy settings, colours, brick set, order groups |
| `scripts/main.gd` | Entry point: XR session, builds everything, routes A / menu input |
| `scripts/workshop.gd`, `room.gd`, `house.gd` | Room shell, table, shelf, baseplate and attached placements |
| `scripts/decor.gd`, `mesh_batch.gd` | The room's look: floor, walls, windows, ceiling and furniture, merged into two static meshes. The self-test fails if any piece blocks the shelf, baseplate or panels, or stands within 2 m of the seat |
| `scripts/brick.gd`, `scenes/brick.tscn`, `block_mesh.gd` | Procedural bricks (box + cylinder studs) with `shape` and `color_name` exports |
| `shaders/outline.gdshader`, `scripts/halo.gd` | Halo: back-face box shell with a constant on-screen width |
| `shaders/ghost.gdshader`, `scripts/ghost.gd` | Pulsing ghost at the goal pose |
| `scripts/hand_input.gd` | Per-hand input abstraction (controllers / hand tracking) |
| `scripts/ray_pointer.gd` | Brick and baseplate aiming assistance, direct hits and hover feedback |
| `scripts/proxy_manager.gd`, `proxy.gd`, `proxy_arc.gd` | Proxies, T/P modes, the world mapping, bezier arcs |
| `scripts/session_plan.gd`, `study.gd` | Session order, trials, steps, acceptance, timing |
| `scripts/session_logger.gd` | Log files |
| `scripts/study_ui.gd`, `start_screen.gd`, `experimenter_menu.gd`, `panel.gd` | Label3D panels |
| `scripts/tutorial.gd` | Tutorial |
| `scripts/display_mode.gd` | VR / passthrough switch (OpenXR alpha blend + Meta passthrough) |
| `data/trials.json` | Generated trials and tutorial models (do not edit by hand) |
| `scripts/blueprint.gd` | Turns layer-by-layer drawings of a model into placement steps and checks they can be built in order |

## Tools

| Command | What it does |
| --- | --- |
| `tools/check.sh` | Headless import + a 300-frame run of the main scene; prints script errors |
| `Godot --headless --path . --xr-mode off --script res://tools/selftest.gd` | Logic self-test: ray picking and the < 8° size check, proxy mapping, T/P modes, hand pinch, step runner, tutorial, logging, menu |
| `Godot --headless --path . --xr-mode off --script res://tools/generate_trials.gd` | Regenerates `data/trials.json` from the models drawn in the script |
| `Godot --path . --xr-mode off res://tools/shot.tscn -- out=/tmp/a.png eye=0,1.2,0 look=0,0.8,-3 fov=60 setup=halos` | Desktop screenshot from any viewpoint (`setup`: `slots`, `halos`, `proxies`, `tutorial`, `ready`, `step`, `break`, `menu`) |
| `tools/deploy.sh` | Exports the debug APK, installs it on the Quest, launches it and prints the Godot log |
| `tools/pull_logs.sh` | Copies all study sessions and kitchen pilot logs from the Quest into `sessions_from_quest/` |

`Godot` above is the Godot 4.7.2 program, for example `Godot.app/Contents/MacOS/Godot` in this folder (git-ignored) or `/Applications/Godot.app/Contents/MacOS/Godot`.

### Keeping the headset awake during development

The Quest sleeps as soon as it is taken off, which cancels launches from the editor or `tools/deploy.sh` ("Timeout while requesting window placement"). Override the proximity sensor until the next reboot:

```bash
adb shell input keyevent KEYCODE_WAKEUP
```

```bash
adb shell am broadcast -a com.oculus.vrpowermanager.prox_close
```

Undo it (do this before running participants, so the headset behaves normally):

```bash
adb shell am broadcast -a com.oculus.vrpowermanager.automation_disable
```

Check with `adb shell dumpsys power | grep -i wakefulness` (expect `Awake`).

## First-time setup on a new machine

1. Godot 4.7.x with export templates installed (Editor → Manage Export Templates).
2. Editor Settings → Export → Android: Java SDK path (JDK 17) and Android SDK path (`~/Library/Android/sdk`).
3. Project → Install Android Build Template (creates `android/`, which is git-ignored).
4. The Godot OpenXR Vendors plugin 5.2.0 is committed in `addons/godotopenxrvendors/`.
5. Quest 3S: Developer Mode on (Meta Horizon app), USB debugging accepted in the headset. Sign in to the **owner profile** (the account that enabled Developer Mode) before plugging in: on another profile the "Allow USB debugging?" prompt never appears and adb stays `unauthorized`.
6. Run `tools/deploy.sh`, or Project → Export → Meta Quest 3S.
