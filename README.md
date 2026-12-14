# Godot 3D Character Creator

A self-contained 3D character creator built with **Godot 4.8**. The avatar is
assembled entirely from procedural meshes at runtime — there are no imported
models, textures or audio files in this repository, so the project opens and
runs with a clean checkout.

## Running

1. Install Godot 4.8 (stable) from <https://godotengine.org>.
2. Open this folder as a project (or import `project.godot`).
3. Press **F5** / **Play**. `res://scenes/main.tscn` is the entry point.

The editor viewport, the game window and a headless export all work the same
way; nothing depends on editor-only features.

## Controls

| Input | Action |
| --- | --- |
| Left mouse drag (outside the panel) | Orbit the camera |
| Right / middle mouse drag | Pan the look-at point |
| Mouse wheel | Zoom |
| `Esc` | Release the mouse (and close popups) |
| `1` / `2` / `0` | Play the idle loop / wave once / stop the clip |

The numeric keys are demo shortcuts for the two built-in clips; the rest of
the animation API is callable from code (see below).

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
scripts/character.gd          builds every mesh, drives the avatar, hosts the joint pivots and clip library
scripts/character_params.gd   plain-data container for all tweaks
scripts/mesh_factory.gd       lathe / sphere-cap / radial-image builders
scripts/material_factory.gd   the handful of StandardMaterial3D looks
scripts/palettes.gd           curated colours used by the swatches + randomizer
scripts/camera_controller.gd  orbit / pan / zoom rig
scripts/creator_ui.gd         the creator panel
scripts/preset_store.gd       JSON preset persistence in user://
```

### How the avatar is built

* Limbs, hands and feet use Godot's parametric `CapsuleMesh` / `SphereMesh`
  resources, so changing a length only updates a property.
* The torso, shirt, trousers and ponytail are revolved profiles ("lathes"):
  a list of `(radius, height)` samples is turned into triangle strips and
  capped with fans. Profiles are recomputed whenever height, build or garment
  length changes.
* Hair is a `SphereMesh` cap (`MeshFactory.sphere_cap`) whose cut angle is
  selected per style; longer styles add a back mass, a ponytail tube or a
  cluster of curl spheres.
* Eyes are layered spheres (sclera, iris, pupil, specular glint) inside an
  eye group that is squashed for a procedural blink.

All builders use `SurfaceTool` with `generate_normals()`, so winding is
outward-facing and shading is smooth without hand-written normals.

### Animation

The avatar doubles as its own rig. The limb chains are node hierarchies —
`ArmL/ArmRest/UpperArm/Forearm/Hand` and `LegL/LegRest/Thigh/Shin/Foot` — so
rotating a joint node poses everything below it. The rebuild-time rest pose
(7° shoulder abduction, 4° leg splay, skull offset) is carried by dedicated
`ArmRest`/`LegRest` nodes and the `NeckPivot`, which keeps animation and the
geometry rebuild from overwriting each other.

Clips are authored in code (`_make_idle_clip`, `_make_wave_clip`) and registered
in an `AnimationLibrary` on a child `AnimationPlayer`, so the project keeps its
"no imported assets" property. Animating node transforms rather than meshes
means clips survive every rebuild: changing height or build re-generates the
geometry underneath while the pose keeps playing.

* `play_animation(name, suspend_blink := false)` starts a clip; returns `false`
  for an unknown name.
* `stop_animation()` returns to the rest pose and resumes the procedural blink.
* `is_playing(name)` and `get_animation_names()` query state.
* Passing `suspend_blink = true` hands the eyes to the clip; the procedural
  blink stands down instead of fighting it.
* The `AnimationPlayer` is packed by the `.tscn` export, so exported characters
  carry their clips with them.

### Data flow

`CreatorUI` owns a `CharacterParams` instance. Every slider, swatch or option
mutates it and forwards it to `Character.set_params()`, which applies colours
immediately and marks the geometry dirty. `Character._process()` performs one
rebuild per frame at most, which keeps dragging sliders smooth.

## Design notes

* **No external assets.** Everything is generated from primitives; the
  project is portable and tiny.
* **Deterministic structure.** Bone-free: each limb is a node hierarchy of
  capsules, so clothing and accessories follow the same transforms. The same
  hierarchy is the animation rig — clips are node transforms, not skinned
  meshes.
* **User data.** Presets and exported scenes go to `user://`, never into the
  project directory, so builds stay read-only.

## Possible next steps

* Add more hair styles by extending `HAIR_CUT` and the cap/back-mass logic in
  `Character`.
* Add new garment meshes by reusing `MeshFactory.lathe` with custom profiles.
* Add an `AnimationTree` state machine (idle → walk → wave) on top of the
  existing clips, plus IK foot planting if a walk cycle is added.
* Swap the node-transform rig for a `Skeleton3D` with per-vertex skin weights
  if smooth elbow/knee bending is ever preferred to rigid capsule segments.
