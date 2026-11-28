# ProxyPile

AR/VR research project for the **Meta Quest 3S**, built with **Godot 4.7** (tested with Godot 4.7.2 .NET; GDScript only, Mobile renderer, OpenXR).

The participant sits in a plain 8 × 8 m workshop. A build table 3 m straight ahead holds a 16 × 16 stud baseplate with a half-built house. A parts shelf about 4 m away, front-right, holds 12 loose bricks. Everything is out of reach, so the participant works through **proxies**. They point a ray at a far object and pull the trigger (the index-finger button), and a 0.6× copy appears in their hand. While a brick proxy is held and a baseplate proxy exists, the real brick follows the brick proxy's pose relative to the baseplate proxy:

```
real_brick = baseplate * (baseplate_proxy⁻¹ * brick_proxy)
```

Two proxy techniques are compared:
- **Temporary (T)**: a proxy fades out (0.15 s) when released.
- **Permanent (P)**: a released proxy parks in mid-air with a cyan halo. It can be regrabbed by touch (6 cm) or by ray, and ray-selecting an object that already has a proxy flies that proxy back to the hand.

These are crossed with two clutter levels: **Low** (3-brick working set, 6 steps) and **High** (9 bricks, 18 steps).

## Running a session

1. Put the headset on the participant, who is seated, facing the table. Launch **ProxyPile** (Library → Unknown Sources).
2. **Start screen** (experimenter, with the controllers):
   - **Thumbstick left/right** changes the participant number. The group is derived from it: P01 = A, P02 = B, P03 = C, P04 = D, then repeating.
   - **B** toggles the preferred hand.
   - **A** starts. This also recenters, so the participant should look straight ahead at the table when you press it.
3. The session runs by itself. Each proxy block runs in this order:
   - a **tutorial** (2 bricks, step-by-step prompts, not logged), finished with **A**
   - **3 practice trials** (2 Low and 1 High, logged with `practice = 1`)
   - the block's two timed cells (6 Low trials × 6 steps, 2 High trials × 18 steps)
   - after each cell: "Take off the headset for a short questionnaire". The scene dims, and **A** continues.
4. Before every trial: "Press A when ready". The trial clock starts on that press.
5. In each step, the goal is a bright pulsing white ghost with a white outline and a thin vertical guide beam. The same ghost appears on the baseplate proxy. A thin line from the real brick to the ghost turns from grey to blue as it gets close. In the tutorial and practice only, a live `mm / °` readout floats above the house. The baseplate glows **yellow**, the target brick has a **red** halo. The brick halo turns **blue** inside the acceptance zone (< 20 mm and < 20°). Releasing the brick proxy inside the zone ends the step: a click sound, haptics on both hands, and the next ghost after 0.5 s. A release outside the zone does not end the step.

Order groups (cells in order; the `|` separates the two proxy blocks):

| Group | Order |
| --- | --- |
| A | T-Low, T-High \| P-High, P-Low |
| B | T-High, T-Low \| P-Low, P-High |
| C | P-Low, P-High \| T-High, T-Low |
| D | P-High, P-Low \| T-Low, T-High |

Trial order within a cell is shuffled with a seed from the participant number. The trial contents come from `data/trials.json`.

### Experimenter menu (hidden)

Hold **both thumbstick clicks for 2 s**. Use the thumbstick up/down to move and **A** to select:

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

The non-preferred hand's ray selects the baseplate; the preferred hand's ray selects bricks. The ray snaps to the nearest selectable within 3°.

## Logs

Each session writes one folder `sessions/<PID>_<yyyymmdd-hhmmss>/`, flushed after every trial:

| File | Contents |
| --- | --- |
| `session.json` | participant, group, build version, date, handedness, input mode, display mode, device, thresholds, and every mode change |
| `events.csv` | `t, trial_t, trial, step, practice, event, object, hand, path, attempt`. Events: `hover, select, create, grab, release, destroy, fly_to_hand, wrong_grab` (ray pick of the wrong brick), `nontarget_touch` (touch grab of another parked proxy), `step_done`, `tracking_lost, tracking_back`, plus `trial_start, trial_end, trial_abort, trial_restart, trial_skip, pause, resume` |
| `steps.csv` | one row per completed step: step, selection and manipulation time, wrong grabs (= wrong selections + non-target touches), regrabs, proxies created, proxies standing, distance error (mm), angular error (deg), practice flag, input and display mode, plus: `attempt` (1, +1 per restart), `use` (1 = first use of the brick in the trial, 2 = reselection), `target_path` (`create`, `fly_to_hand`, `touch` or `held`), `wrong_selections`, `nontarget_touches`, `outside_releases` (target released outside the zone), `tracking_lost_s` (head or either hand untracked), `fps_mean`, `fps_min`, and `trial_completed` (0 for steps of a restarted, skipped or cut-off trial: drop these in analysis) |
| `tutorial.csv` | diagnostics only, not study data: about 2 rows per second during the tutorial (stage, which hand holds which proxy, live and closest distance/angle errors) plus every tutorial proxy event |
| `poses.csv` | 30 Hz while a step runs: head, both hands, every proxy (position + quaternion), long format |

On the Quest the folder is `user://sessions`, which is the app's internal storage (`/data/user/<id>/org.proxypile.app/files/sessions`). Each headset profile is a separate Android user with its own copy of the app and its own logs: the owner profile is user 0, a second profile is e.g. user 10 (`adb shell pm list users`). adb cannot read app folders on `/sdcard` for secondary users, so pull the logs from the debug build with:

```bash
tools/pull_logs.sh
```

This copies everything into `sessions_from_quest/sessions/` (git-ignored). It pulls from the profile that is active now (`adb shell am get-current-user`); for another profile run `QUEST_USER=10 tools/pull_logs.sh`. It uses `adb exec-out run-as org.proxypile.app --user <id> tar c -C files sessions`, so it needs a **debug** build, which is what `tools/deploy.sh` installs. At startup the app prints where logs will go:

```bash
adb logcat -s godot:* | grep "session logs"
```

Definitions:
- **selection time**: step start until the target's brick proxy is held while a baseplate proxy exists (held, or parked in P mode).
- **manipulation time**: step time minus selection time.
- **wrong grab**: grabbing a proxy of a non-target brick.
- **regrab**: grabbing the target or baseplate proxy again within the same step.
- **angular error**: the smallest error over the brick's symmetric turns about its own up axis (1×2, 1×4, 2×3, 2×4: 0/180°; 2×2: 0/90/180/270°). `angle_raw_deg` holds the unsymmetrised error.
- **wrong_hand** event: trigger pressed while pointing at an object that belongs to the other hand. The participant sees a 3 s hint.

## Code map

| Path | Purpose |
| --- | --- |
| `scripts/config.gd` | **All study constants**: acceptance zone, scale, layout, proxy settings, colours, brick set, order groups |
| `scripts/main.gd` | Entry point: XR session, builds everything, routes A / menu input |
| `scripts/workshop.gd`, `room.gd`, `house.gd` | Room shell, table, shelf, baseplate + house, 24 goal slots (10 top, 7 wall face, 7 roof) |
| `scripts/brick.gd`, `scenes/brick.tscn`, `block_mesh.gd` | Procedural bricks (box + cylinder studs) with `shape` and `color_name` exports |
| `shaders/outline.gdshader`, `scripts/halo.gd` | Halo: back-face box shell with a constant on-screen width |
| `shaders/ghost.gdshader`, `scripts/ghost.gd` | Grey see-through ghost at the goal pose |
| `scripts/hand_input.gd` | Per-hand input abstraction (controllers / hand tracking) |
| `scripts/ray_pointer.gd` | Thin ray, hover highlight, 3° snap cone |
| `scripts/proxy_manager.gd`, `proxy.gd`, `proxy_arc.gd` | Proxies, T/P modes, the world mapping, bezier arcs |
| `scripts/session_plan.gd`, `study.gd` | Session order, trials, steps, acceptance, timing |
| `scripts/session_logger.gd` | Log files |
| `scripts/study_ui.gd`, `start_screen.gd`, `experimenter_menu.gd`, `panel.gd` | Label3D panels |
| `scripts/tutorial.gd` | Tutorial |
| `scripts/display_mode.gd` | VR / passthrough switch (OpenXR alpha blend + Meta passthrough) |
| `data/trials.json` | Generated trials (do not edit by hand) |

## Tools

| Command | What it does |
| --- | --- |
| `tools/check.sh` | Headless import + a 300-frame run of the main scene; prints script errors |
| `Godot --headless --path . --xr-mode off --script res://tools/selftest.gd` | Logic self-test: ray picking and the < 8° size check, proxy mapping, T/P modes, hand pinch, step runner, tutorial, logging, menu |
| `Godot --headless --path . --xr-mode off --script res://tools/generate_trials.gd` | Regenerates `data/trials.json` (fixed seed `20261125`) |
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
