# ProxyPile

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

## Potion lab pilot (current start scene)

The app now starts in `scenes/potion_lab.tscn`, a short pilot. The full study and its tutorial (`scenes/main.tscn`) are unchanged; set `run/main_scene` back to it in `project.godot` to run the study.

The participant sits in a stone potion lab at night. An iron cauldron bubbles over a fire 2 m ahead. Behind it, an apothecary cabinet 3.5 m away holds 18 bottles: nine bottle shapes, each in two liquids, so every bottle looks small (about 2–3°) and has a lookalike. Both potions are brewed by pouring:

1. Non-preferred hand: point at the cauldron and pull the trigger. A mini cauldron appears in that hand (yellow).
2. Preferred hand: point at the bottle glowing red and pull the trigger. A mini bottle appears (red).
3. Tip the mini bottle into the white outline on the mini cauldron. The real bottle tips over the real cauldron in the same way.
4. When the outline turns blue (mouth within 30 mm, bottle axis within 20°), let go. The bottle pours, the brew changes colour and the bottle floats home.

The rule for real objects is the same in both techniques: **a bottle leaves the cabinet only while its mini copy is held**. Let go and it floats back, poured or not. The techniques differ only in what happens to the mini copy:

- **Temporary**: the mini copy vanishes on release. The next time that bottle is needed, the participant points at it in the cabinet again.
- **Permanent**: the mini copy stays floating where it was released, with a cyan outline and an arc to its real object. To use it again, the participant grabs it by hand (touch) or points at it or its real bottle, and it flies back to the hand. The mini cauldron can also be parked and still works as the reference.

Each potion is 5 pours over 3 bottles in the order A B A C B, so steps 3 and 5 reuse a bottle. With permanent copies those reuse steps need no trip back to the cabinet; with temporary ones they do. Potion 1 (Giggle Tonic) uses temporary copies and potion 2 (Dragon's Breath) uses permanent copies. Its pour spots mirror potion 1's, so the two parts are equally hard. A recipe scroll on the left tracks progress and gives a hint for the next action. Finished potions fly to a trophy stand on the right.

Controls: **A** continues on the cards, **B** on the first card switches to left-handed. Each run writes `user://potion_logs/pilot_<time>.json` (on the Quest this is the app's private storage; copy it off with `adb exec-out run-as org.proxypile.app --user 10 tar c -C files potion_logs | tar x`). The file holds every proxy event, plus one record per pour: time, time to first move the bottle, far selections (ray creates), touch regrabs, fly-back regrabs, wrong bottles, missed releases, whether the bottle was a reuse, and final pose error. A summary per potion splits time into first-use and reuse steps.

Code: `scripts/potion/` (`potion_lab.gd` runs the pilot and is the world for `ProxyManager`; `potion_data.gd` holds the bottles, recipes and pour spots; `cauldron.gd`, `ingredient.gd`, `lab_room.gd`, `lab_sounds.gd`, `potion_log.gd`, `lab_main.gd`). `ProxyManager` no longer depends on the brick workshop: any scene with an `anchor`, `target_candidates()`, `ghost` and `on_proxy_released()` can use it. Self-test: `Godot --headless --path . --xr-mode off --script res://tools/lab_selftest.gd`.

The lab uses no point lights (`OmniLight3D`): on the Quest they turned the whole view a flat dark colour after a short while, so the firelight is painted into vertex colours instead. To switch effects off on the headset without a rebuild, write `{"off": ["steam", "particles", "bubbles", "specular", "flames"]}` (any subset) to the app's `files/debug_flags.json` with `adb shell run-as org.proxypile.app` and restart the app (`scripts/potion/debug_flags.gd`).

## Running a session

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

This copies everything into `sessions_from_quest/sessions/` (git-ignored). Look for `<name>_<PID>_<yyyymmdd-hhmmss>/results.json` inside that directory. The script pulls from the profile that is active now (`adb shell am get-current-user`); for another profile run `QUEST_USER=10 tools/pull_logs.sh`. It uses `adb exec-out run-as org.proxypile.app --user <id> tar c -C files sessions`, so it needs a **debug** build, which is what `tools/deploy.sh` installs. When a participant session starts, the app prints its log path.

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
| `tools/pull_logs.sh` | Copies all session logs from the Quest into `sessions_from_quest/` |

`Godot` above is `~/Godot/Godot_mono.app/Contents/MacOS/Godot`.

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
