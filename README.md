# Godot 3D Character Creator

A self-contained 3D character creator built with **Godot 4.7.2**. The avatar is
assembled entirely from procedural meshes at runtime - there are no imported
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
The site rebuilds on every push to `main`; the workflow can also be run
manually from the Actions tab. The export is verified before anything is
published, and the built site is downloadable as a `web-build` artifact on
each run.

The site uses the character icon in `assets/icon.png` as its web bookmark
(`config/icon` in `project.godot` + `html/export_icon=true`), so the browser
tab shows the character instead of the engine's default.

## Portrait layout

The project runs with `window/stretch/mode="disabled"`, so the game renders at
the real screen size instead of a 1280×800 canvas letterboxed with black bars.
That is what makes the mobile layout reachable: on any phone, the viewport is
its actual size, and the app reads it on every resize.

When the viewport is taller than it is wide (a phone in portrait orientation,
e.g. the web demo on a narrow screen), the creator switches to a mobile layout:
the avatar is framed entirely in the area above the sheet (camera zoom and
vertical offset are recomputed so the whole character — feet to crown — stays
visible and never runs behind the controls), and the panel becomes a
full-width bottom sheet. The sheet is tabbed — Wardrobe, Body, Motion, Face and
Presets in a 3-column grid — and the Face/Hands/Feet/Full body row sits pinned
to the bottom of the sheet, so every page scrolls underneath it. Dialogs shrink
to fit the screen — the Export 2D sprites sheet keeps its summary and action
buttons pinned to the bottom so nothing essential gets hidden.

The layout is re-read from the viewport on every resize, so it always
refreshes on orientation change, window resizing and mobile chrome showing or
hiding; the sprite export dialog re-sizes and re-centers itself while open.
Portrait and landscape controls are deliberately large enough to be useful on
touch: buttons, sliders and pickers are 44 px tall in landscape and 48 px in
portrait, swatches are 40 px+, the tab grid and the Face/Hands/Feet/Full body
row all use the same sizing (re-applied on every resize). The bottom sheet is
airy — more spacing between sections — and every control remains reachable in
portrait: each page scrolls, the Face/Hands/Feet/Full body row is pinned at
the bottom of the sheet, and every settings row in the sprite export dialog
stays reachable since the dialog's buttons and progress stay pinned to the
bottom.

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
| Edit face / Face | Open the face editor and centre the camera on the head |
| Hands / Feet | Inspect gloves or footwear up close |
| Full body | Return to the whole character |
| `Esc` | Release the mouse (and close popups) |
| `1` | Idle with breathing and a small shift in posture |
| `2` | Wave once |
| `3` | Walk in place |
| `4` | Jump and land |
| `5` | Crouch down and rise |
| `F` | Fight idle |
| `J` / `K` | Jab / cross |
| `L` / `U` | Hook / uppercut |
| `Z` / `X` / `C` | Low / mid / high kick |
| `0` | Stop and stand still |

Use the Motion page or the number keys. The preview starts in idle.
Jump and wave play once, then return to the previous loop or standing pose.
The **Fight** buttons work with any outfit. Each strike plays once and
returns to **Fight Idle**. Select **Idle** or **Stop** to leave the stance.
Drag to a side view to compare reach and kick height.

![Fight stance, punches and kicks](docs/fight-preview.webp)

[Compare the eight poses](docs/fight-poses.png) - [See the controls](docs/fight-controls.png)

## Eight-direction 2D sprites

![One second of walking in all eight directions at 24 fps](docs/eight-directions.webp)

1. Dress your character and choose **Export 2D sprites** in the **Presets** page.
2. Choose **Walk only**, **Movement**, **Fight** or **All animations**. Start with
   96 × 96 pixels, 24 fps and the 20° raised view. The camera angle and framing
   stay fixed throughout the set, independent of the 3D preview.
3. Choose **Export ZIP**. When the render finishes, choose **Show ZIP in folder**
   on desktop or **Download ZIP** on the web. Desktop ZIPs are saved in `user://`.
4. Extract each ZIP to a separate folder inside your Godot project. After the
   PNGs import, instance `character.tscn` or use `frames.tres` on an existing
   AnimatedSprite2D. Keep the files together. The scene already positions the
   character's ground point at the node origin.

**Output resolution** sets the size of each square frame, including transparent
padding. Choose a preset or select **Custom** to enter any whole number from
16 to 512 pixels. The dialog shows the PNG count and largest sheet dimensions
before export. Resolution and frame rate are independent.

The full set contains 13 actions in eight directions. Each walk loop includes
both footfalls. At 24 fps it uses 24 frames per direction and 192 frames total.
The loop wraps directly to the first pose. One-shot actions include their final
pose and stop there. In your game, use `animation_finished` to return to idle
or fight idle.

For a Godot 2D movement vector with positive Y pointing down, use the following
on the parent of the exported Character. Keeping the current frame when turning
avoids restarting the stride.

```gdscript
const FACING := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
@onready var actor: AnimatedSprite2D = $Character
var facing := "s"

func show_motion(direction: Vector2) -> void:
    if direction.is_zero_approx():
        if actor.sprite_frames.has_animation("idle_" + facing):
            actor.play("idle_" + facing)
        else:
            actor.pause()
        return
    facing = FACING[posmod(roundi(direction.angle() / (PI / 4.0)), 8)]
    var frame := actor.frame
    var progress := actor.frame_progress
    var walking := actor.animation.begins_with("walk_")
    actor.play("walk_" + facing)
    if walking:
        actor.set_frame_and_progress(frame, progress)
```

Other engines can use the transparent PNGs and `animations.json`. Directions
run down each sheet in the order S, SE, E, NE, N, NW, W, SW. Read each
direction's block from left to right, then down. Long clips wrap to keep each
texture within 4096 × 4096. Use `frames`, `columns` and `rows_per_direction`
to skip padding. When an animation spans multiple PNGs, read the ordered
`files` array. Divide the zero-based frame number by `frames_per_sheet` and
round down for the file index. Use the remainder as the frame within that file.
The JSON includes the ground anchor in pixels from the top
left, loop flags and exact playback rates to preserve clip duration.

## Facial features

Choose the **Face** tab or **Face** below the preview. Use the
arrows or dropdowns to try styles, then fine-tune them with the sliders.

| Feature | Styles | Adjustments |
| --- | --- | --- |
| Face | Classic, round, oval, square, heart | Jaw width and chin length |
| Eyes | Classic, round, almond, relaxed | Size, spacing, tilt and colour |
| Mouth | Smile, neutral, smirk, grin, laugh, frown, surprised | Width and height |
| Eyebrows | Soft, straight, arched, angled, worried, none | Height, thickness and tilt |

**Reset face** restores the default features and eye colour while keeping
the body, skin, hair and wardrobe. **Done** returns to the full-body view.
Save the look in a preset slot to reuse it. Older presets keep their saved
eye colour and use the classic face. The current face appears in both the
3D scene and every direction of a sprite export.

![Eight examples rendered in the face editor](docs/face-options.png)

## Wardrobe

Use the arrows to try the next or previous item, or open a list to pick a
specific style. Hats, outfits, capes, shoes, gloves, facial hair and glasses
are independent. **Randomize look** includes all seven choices. **Reset** restores the original hoodie.

* [20 new hats](docs/hats.png) include five helmets, five crowns and wreaths,
  five fantasy hats and five other styles. The baseball cap is still available.
* [20 new outfits](docs/wardrobe.png) include five robes, five dresses and
  gowns, five jackets and coats, and five adventure outfits.
* [Five capes](docs/capes.png) can be layered over any outfit. Drag to see
  the back. Choose **No cape** to remove the layer.
* **Shoes** adds [10 footwear styles](docs/footwear.png) alongside the
  original sneakers, including boots, sandals, slippers and sabatons.
* **Gloves** adds [10 hand styles](docs/gloves.png) including mittens,
  fingerless gloves, wraps and gauntlets. Choose **Bare hands** to remove them.
* **Beard** adds [10 facial hair styles](docs/facial-hair.png) including
  moustaches, sideburns and braided beards. Choose **Clean shaven** to reset.

Use **Hands** to inspect the right glove. This view stops active gestures and
movement so the hand stays in frame. **Feet** shows both shoes. Start a walk,
jump or crouch to return to the full body, or click **Full body**.

**Colours & fit** changes fabric, contrast, hat, cape, shoe, glove and beard
colours independently. Some styles use the hat dye on plumes or gems. Use **Hem length** to
adjust a skirt or robe, or trouser length on outfits without a skirt. Robes
and dresses have fitted leggings. Sleeves adjust separately.

![Hat and outfit combinations](docs/wardrobe.png)

### Other controls

The panel is organised as tabbed pages — **Wardrobe**, **Body**, **Motion**,
**Face** and **Presets** — with the header row giving **Randomize**, **Reset**,
**Layout** (flip the layout) and **Preview** quick actions.

* **Wardrobe** - hats, outfits, capes, shoes, gloves, beards, glasses and the
  colours & fit section (fabric, contrast, hat and cape dyes, shoes, gloves,
  beard, sleeve and hem lengths).
* **Body** - height, build (shoulder width / bulk) and head size, then skin
  tone and hair (six styles plus a colour picker with swatches).
* **Motion** - every animation button (idle, walk, jump, crouch, wave, fight
  idle, strikes and Stop) with the keyboard shortcut shown on each row.
* **Face** - the facial features editor: shapes first, sliders for fine-tuning,
  **Reset face** and **Done** (returns to the full-body view).
* **Presets** - save the current look to slot A/B/C and load it again later,
  export the character as a `.tscn` scene, and export 2D sprites. Presets live
  in `user://presets/` and survive editor restarts. Older
  presets with the cap accessory load it as a hat in the original top colour.
  Presets from before version 3 start with sneakers, bare hands and a clean
  shave. The initial beard colour comes from the saved hair colour.

* **Edit face** - [facial features](#facial-features). Glasses and beards are
  under **Wardrobe**.

## Architecture

```
scenes/main.tscn              scene graph (root, avatar, camera rig, UI)
scripts/main.gd               environment, lights, stage, wiring
scripts/character.gd          proportions, joint pivots and animation library
scripts/avatar_motion.gd      joint animation and foot placement
scripts/avatar_details.gd     hairstyles, accessories, materials and clothing
scripts/face_geometry.gd      head profile, eye placement, brows and mouth
scripts/wardrobe_catalog.gd   stable style IDs, labels and camera clearance
scripts/wardrobe_parts.gd     shared mesh builders and dye materials
scripts/headwear.gd           helmets, crowns and hats
scripts/outfits.gd            fitted tops, sleeves, skirts and coat tails
scripts/capes.gd              pleated cape panels and shoulder details
scripts/footwear.gd           shoes on the feet and boot shafts on the shins
scripts/gloves.gd             hand geometry, glove panels and cuffs
scripts/facial_hair.gd        moustache, beard and sideburn curves
scripts/character_params.gd   plain-data container for all tweaks
scripts/mesh_factory.gd       elliptical profiles, tapered curves and primitive meshes
scripts/material_factory.gd   the handful of StandardMaterial3D looks
scripts/palettes.gd           curated colours used by the swatches + randomizer
scripts/camera_controller.gd  orbit / pan / zoom rig
scripts/creator_ui.gd         the creator panel
scripts/sprite_dialog.gd      sprite settings, progress and ZIP handoff
scripts/sprite_export.gd      eight-view capture, PNG sheets and Godot resources
scripts/preset_store.gd       JSON preset persistence in user://
```

### How the avatar is built

* The head and garments use elliptical cross sections with independent width,
  depth and forward offset. Brows and mouths follow the head surface as the
  jaw changes. Tapered curves shape the hair and trim.
* The eyes share a blink pivot. The irises, pupils and catchlights are separate
  pieces, so changing eye colour preserves the highlights.
* Height and head size adjust joint positions and scales. Each arm and leg keeps
  its joint nodes when the user changes sleeve or trouser length.
* The hairstyles adapt to open crowns and closed hats. Colour changes
  update shared materials without regenerating meshes.
* Robes, dresses and long coats have a front pleat that opens as the kicking
  knee rises and closes on recovery. The trim moves with the fabric.
* Cape clasps stay on the shoulders while the train swings from the nape.
  The cape fits over the hem, with the hood and puffed sleeves tucked away.
  These movements use animation tracks and blend shapes. Export a fresh
  character scene to update an older rig.

![Cape fit and front pleats during low, mid and high kicks](docs/garment-motion.png)

### Animation

![Idle, walk, crouch and jump](docs/animation-preview.webp)

The rig scales with the character. Its hip pivot drives both leg chains and
the chest, which carries the arms, neck and head. During clip construction,
a two-link leg solver computes thigh, knee and ankle rotations from foot
targets. The resulting tracks are ordinary Godot animations and remain
valid when the creator rebuilds clothing or changes body proportions.

Call `play_animation("walk")` on the creator's character node to start a
loop. Jump, wave and crouch are one-shots: they play once, then return to the
previous clip, or to idle/stop if none was playing. Crouch lowers, pauses
briefly, rises and returns upright. Use `stop_animation()` for the neutral
pose. The optional second argument to `play_animation` suspends blinking while
the clip plays.

Exported scenes start in the neutral pose and include all 13 clips on a
child `AnimationPlayer`. To play a walk and jump from a script on the exported
root, use the built-in player directly.

```gdscript
func _ready() -> void:
    $AnimationPlayer.play("walk")

func jump() -> void:
    $AnimationPlayer.play("jump", 0.12)
    $AnimationPlayer.queue("walk")
```

The fight clips are `fight_idle`, `jab`, `cross`, `hook`, `uppercut`,
`low_kick`, `mid_kick` and `high_kick`. On exported scenes, queue
`fight_idle` to reproduce the preview's automatic recovery.

```gdscript
func strike(clip: StringName) -> void:
    $AnimationPlayer.play(clip, 0.075)
    $AnimationPlayer.queue("fight_idle")
```

These clips provide animation only. Your game controls hit detection,
damage and movement. Walk cycles in place. Move the character root with your game controller.
Jump supplies visual lift on the hips. If your physics controller also moves
the root vertically, account for that lift before using both together.

After importing the project, run the headless checks. The final command needs
a graphical renderer and exercises the full sprite export.

```bash
godot --headless --script res://tests/avatar_motion_test.gd
godot --headless --script res://tests/wardrobe_test.gd
godot --headless --script res://tests/face_features_test.gd
godot --headless --script res://tests/sprite_export_test.gd
godot --script res://tests/sprite_export_test.gd -- --full
```

### Data flow

`CreatorUI` owns a `CharacterParams` instance. Every slider, swatch or option
mutates it and forwards it to `Character.set_params()`, which queues the update for the next frame. `Character._process()` performs one
rebuild per frame at most, which keeps dragging sliders smooth.

## Design notes

* **No external assets.** Everything is generated from primitives; the
  project is portable and tiny.
* **Deterministic structure.** Bone-free: each limb is a node hierarchy of
  meshes, so clothing and accessories follow the same transforms. The same
  hierarchy is the animation rig - clips are node transforms, not skinned
  meshes.
* **User data.** Presets and exported scenes go to `user://`, never into the
  project directory, so builds stay read-only.

## Possible next steps

* Add hairstyles in `avatar_details.gd` and update the style options and palettes.
* Swap the node-transform rig for a `Skeleton3D` with per-vertex skin weights
  if smooth elbow and knee bending is needed.
