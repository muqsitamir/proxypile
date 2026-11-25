# ProxyPile

AR/VR research project for the **Meta Quest 3S**, built with **Godot 4.7** (tested against Godot 4.7.2 .NET).

## What's in here

| Path | Purpose |
| --- | --- |
| `project.godot` | OpenXR on, Mobile renderer, Jolt physics, hand tracking extensions on, ETC2/ASTC textures |
| `scenes/main.tscn` | Minimal XR scene: floor, reference cube, `XROrigin3D`, camera, two controllers, two tracked hands |
| `scripts/main.gd` | Starts the OpenXR session, picks 90 Hz (falls back to the highest rate), pauses when the headset menu opens |
| `scripts/controller.gd` | Controller visual that tints with the trigger; A/B/X/Y gives a haptic pulse |
| `scripts/hand_joints.gd` | Draws the 26 OpenXR hand joints as spheres (core Godot, no plugin needed) |
| `export_presets.cfg` | "Meta Quest 3S" Android preset: arm64, OpenXR, Meta plugin on, hand tracking optional |

## First-time setup

1. **Open the project** in Godot 4.7 (`Godot_mono.app` is fine; this project only uses GDScript).
   On first open Godot creates `openxr_action_map.tres` with the default action map. Commit it.
2. **Install the Godot OpenXR Vendors plugin** (v5.2.0 or newer):
   `AssetLib` tab → search "Godot OpenXR Vendors" → Download → Install.
   It lands in `addons/godotopenxrvendors/`. Then **Project → Project Settings → Plugins** if anything needs enabling.
3. **Install the Android build template**: **Project → Install Android Build Template…** (creates `android/`, which is git-ignored).
4. **Editor Settings → Export → Android**: set the Java SDK path (JDK 17) and Android SDK path
   (Android Studio's SDK is usually at `~/Library/Android/sdk`).
5. **Quest 3S**: enable Developer Mode in the Meta Horizon app, connect over USB-C, accept the USB debugging prompt in the headset.
6. **Project → Export → Meta Quest 3S → Export Project**, or press the one-click deploy (Android icon) in the editor toolbar.

The release keystore is not committed. Godot uses its debug keystore for debug builds.
Keep release signing details in `export_credentials.cfg`, which is git-ignored.

## Testing without the headset

Copy the `xr-simulator` addon from your existing projects into `addons/` and add its
`XRSimulator.tscn` to `main.tscn` to drive the camera and controllers with mouse and keyboard on the desktop.

## Next steps

- Swap the joint spheres for Meta's hand mesh with `OpenXRFbHandTrackingMesh` + `XRHandModifier3D` (needs the vendors plugin).
- Turn on passthrough for mixed reality: `xr/openxr/extensions/meta/passthrough` plus an `OpenXRFbPassthroughExtension` setup.
