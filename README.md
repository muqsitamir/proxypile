<div align="center">

# Permanent Proxies Under Clutter: Reuse Is Not Free

**Faizyab Ali Shah · Muhammad Muqsit Islam · Muhammad Zunayed Islam · Ghourab Roy**

University of Bordeaux

[![Paper](https://img.shields.io/badge/Paper-PDF-b31b1b)](docs/paper/proxypile_vrw.pdf)
[![Study report](https://img.shields.io/badge/Study_report-PDF-2F6FA8)](docs/ProxyPile_user_study.pdf)
[![Download the app](https://img.shields.io/badge/Download-Quest_app-B8661A)](https://github.com/muqsitamir/proxypile/raw/main/apk/ProxyPile.apk)
[![Meta Quest 3S](https://img.shields.io/badge/Meta-Quest_3S-1E2A30)](#quick-start)
[![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/download/archive/)

<img src="docs/paper/proxypile.gif" width="600" alt="Headset recording. A temporary copy vanishes after it is poured into the pot. A permanent copy stays floating and is grabbed again. The last frame says steps took 28% longer with permanent copies.">

</div>

## What is this?

In virtual reality, many things are too far away to grab. One solution is a **proxy**: a mini copy that appears in your hand. Move the copy, and the real object moves too.

But what should happen to the copy once you have used it?

- **Temporary:** it vanishes. If you need it again, you make a new one.
- **Permanent:** it stays floating in the air, ready to be grabbed again.

An earlier study ([Yang et al., 2025](https://doi.org/10.1109/VRW66409.2025.00311)) found that permanent copies were faster, but did not test what happens when many of them pile up. So we built **ProxyPile**, a VR kitchen where you cook by following a recipe and the copies do pile up.

## What we found

We ran a small pilot study: 15 people, 60 dishes, 690 cooking steps.

| | Temporary | Permanent |
| --- | :---: | :---: |
| **Speed** | Faster | 28% more time per step |
| **Using an item again** (typical time) | 3.6 s, with a new copy | 3.9 s by touch, 4.7 s by pointing |
| **Grabs of something other than the next item** | 26 | 169 |
| **Preferred by** (3 had no preference) | 5 people | 7 people |

**In short:** keeping copies around has a cost, because people have to manage them. About half of the 169 extra grabs were of the copy they had just used, apparently to move it out of the way.

This is a pilot, and making a new copy was quick in our app, which left little time for reuse to save. The [paper](docs/paper/proxypile_vrw.pdf) covers the method, statistics and limits in two pages.

## Quick start

### Play it on a Quest (about 5 minutes)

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

<details>
<summary><b>No headset? Look around the kitchen on a computer</b></summary>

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

</details>

<details>
<summary><b>Build and install the app yourself</b></summary>

This needs the Android tools, so it takes longer to set up the first time.

1. Install Godot 4.7.2 (the standard version, not .NET, from [godotengine.org/download/archive](https://godotengine.org/download/archive/)) and, in Godot, **Editor → Manage Export Templates → Download and Install**.
2. Install **JDK 17** (for example [Temurin 17](https://adoptium.net/temurin/releases/?version=17)) and **Android Studio**, which brings the Android SDK.
3. In Godot, **Editor → Editor Settings → Export → Android**: set the Java SDK path and the Android SDK path (on a Mac usually `~/Library/Android/sdk`).
4. **Project → Install Android Build Template**.
5. Connect the Quest as described above, then **Project → Export → Meta Quest 3S → Export Project** to make `ProxyPile.apk`, and install it as described above. You can also click the **Remote Deploy** button (top right of the editor) to build, install and start it in one go.

On a Mac, `tools/deploy.sh` does step 5 from a terminal (it expects Godot at `Godot.app` in this folder, or set `GODOT=/path/to/Godot`).

</details>

## Find your way around

| Where | What |
| --- | --- |
| [`docs/paper/`](docs/paper) | The two-page paper and its figures |
| [`docs/ProxyPile_user_study.pdf`](docs/ProxyPile_user_study.pdf) | The longer study report |
| [`apk/`](apk) | The ready-to-install Quest app |
| [`scenes/kitchen.tscn`](scenes/kitchen.tscn) | The kitchen, which you can open in Godot |
| [`scripts/kitchen/`](scripts/kitchen) | The code for the kitchen |
| [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) | Technical notes: how it works, the log files, the tools, and our earlier brick-building study |

Participants' logs and filled-in forms are private, so they are not in this repository.

## Citation

```bibtex
@misc{shah2026proxies,
  title  = {Permanent Proxies Under Clutter: Reuse Is Not Free},
  author = {Shah, Faizyab Ali and Islam, Muhammad Muqsit and Islam, Muhammad Zunayed and Roy, Ghourab},
  year   = {2026},
  url    = {https://github.com/muqsitamir/proxypile}
}
```

This project builds on B. Yang, J.-S. Liu, X. He, B. Tversky and S. Feiner, [*Permanent Proxies for Bimanual Selection and Manipulation in VR*](https://doi.org/10.1109/VRW66409.2025.00311), IEEE VRW 2025.
