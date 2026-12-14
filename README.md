# Godot 3D Character Creator

A self-contained 3D character creator built with **Godot 4.7.2**. The avatar is
assembled entirely from procedural meshes at runtime — there are no imported
models, textures or audio files in this repository, so the project opens and
runs with a clean checkout.

![Character creator preview](docs/character-creator.png)

## Running

1. Install Godot 4.7.2 (stable) from <https://godotengine.org>.
2. Open this folder as a project (or import `project.godot`).
3. Press **F5** / **Play**. `res://scenes/main.tscn` is the entry point.

The editor viewport, the game window and a headless export all work the same
way; nothing depends on editor-only features.

## Web demo

A browser build is published to GitHub Pages:

<https://mccarthyah.github.io/godot-3d-character-creator/>

`.github/workflows/web.yml` downloads Godot 4.7, exports the `Web` preset from
`export_presets.cfg` and publishes `build/web` with `actions/deploy-pages`.
The site rebuilds on every push to this branch; the workflow can also be run
manually from the Actions tab.

To produce the same bundle locally:

```bash
godot --headless --path . --export-release "Web"
```

Then serve `build/web/` with any static server, for example
`python3 -m http.server -d build/web`. In a browser, `user://` is a virtual
filesystem backed by IndexedDB, so presets persist per browser rather than per
machine.

## Controls

| Input | Action |
| --- | --- |
| Left mouse drag (outside the panel) | Orbit the camera |
| Right / middle mouse drag | Pan the look-at point |
| Mouse wheel | Zoom |
| Face / Full body | Frame the head or reset the view to the whole character |
| `Esc` | Release the mouse (and close popups) |
| `1` | Idle with breathing and a small shift in posture |
| `2` | Wave once |
| `3` | Walk in place |
| `4` | Jump and land |
| `5` | Hold a crouch |
| `0` | Stop and stand still |

Use the Animations panel or the number keys. The preview starts in idle.
Jump and wave play once, then return to the previous loop or standing pose.

Everything else lives in the left panel:

* **Body** — height, build (shoulder width / bulk) and head size.
* **Skin** — skin tone swatch row plus a fine-grained colour picker.
* **Hair** — six styles (bald, short, bob, long, ponytail, curly) and a colour
  picker with swatches.
* **Face** — eye colour and accessories (glasses or a cap).
* **Outfit** — top and bottom colours, sleeve length (sleeveless → full) and
  trouser length (shorts → full).
* **Presets** — save the current look to slot A/B/C and load it again later.
  Presets live in `user://presets/` and survive editor restarts.
* **Export character (.tscn)** — packs the generated avatar into a scene file
  under `user://` that can be placed in another project.

## Architecture

```
scenes/main.tscn              scene graph (root, avatar, camera rig, UI)
scripts/main.gd               environment, lights, stage, wiring
scripts/character.gd          proportions, joint pivots and animation library
scripts/avatar_motion.gd      joint animation and foot placement
scripts/avatar_details.gd     facial features, hairstyles, accessories and clothing
scripts/character_params.gd   plain-data container for all tweaks
scripts/mesh_factory.gd       elliptical profiles, tapered curves and primitive meshes
scripts/material_factory.gd   the handful of StandardMaterial3D looks
scripts/palettes.gd           curated colours used by the swatches + randomizer
scripts/camera_controller.gd  orbit / pan / zoom rig
scripts/creator_ui.gd         the creator panel
scripts/preset_store.gd       JSON preset persistence in user://
```

### How the avatar is built

* The head and garments use elliptical cross sections with independent width,
  depth and forward offset. Tapered curves shape the hair, brows, smile and trim.
* The eyes share a blink pivot. The irises, pupils and catchlights are separate
  pieces, so changing eye colour preserves the highlights.
* Height and head size adjust joint positions and scales. Each arm and leg keeps
  its joint nodes when the user changes sleeve or trouser length.
* The six hairstyles share a head shape. Changing styles or putting on a cap
  rebuilds only the hair. Colour changes update shared materials.

### Animation

![Idle, walk, crouch and jump](docs/animation-preview.webp)

The rig scales with the character. Its hip pivot drives both leg chains and
the chest, which carries the arms, neck and head. During clip construction,
a two-link leg solver computes thigh, knee and ankle rotations from foot
targets. The resulting tracks are ordinary Godot animations and remain
valid when the creator rebuilds clothing or changes body proportions.

Call `play_animation("walk")` on the creator's character node to start a
loop. Use `stop_animation()` for the neutral pose. The optional second
argument to `play_animation` suspends blinking while the clip plays.

Exported scenes start in the neutral pose and include all five clips on a
child `AnimationPlayer`. To play a walk and jump from a script on the exported
root, use the built-in player directly.

```gdscript
func _ready() -> void:
    $AnimationPlayer.play("walk")

func jump() -> void:
    $AnimationPlayer.play("jump", 0.12)
    $AnimationPlayer.queue("walk")
```

Walk cycles in place. Move the character root with your game controller.
Jump supplies visual lift on the hips. If your physics controller also moves
the root vertically, account for that lift before using both together.

After importing the project, run the motion checks with
`godot --headless --script res://tests/avatar_motion_test.gd`.

### Data flow

`CreatorUI` owns a `CharacterParams` instance. Every slider, swatch or option
mutates it and forwards it to `Character.set_params()`, which queues the update for the next frame. `Character._process()` performs one
rebuild per frame at most, which keeps dragging sliders smooth.

## Design notes

* **No external assets.** Everything is generated from primitives; the
  project is portable and tiny.
* **Deterministic structure.** Bone-free: each limb is a node hierarchy of
  meshes, so clothing and accessories follow the same transforms. The same
  hierarchy is the animation rig — clips are node transforms, not skinned
  meshes.
* **User data.** Presets and exported scenes go to `user://`, never into the
  project directory, so builds stay read-only.

## Possible next steps

* Add hairstyles in `avatar_details.gd` and update the style options and palettes.
* Swap the node-transform rig for a `Skeleton3D` with per-vertex skin weights
  if smooth elbow and knee bending is needed.
