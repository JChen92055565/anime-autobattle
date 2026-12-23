# Blender → game checklist

Everything you need to get a model from Blender into the game looking right.
Your teammate doesn't need Blender to see your work: the game only uses the exported `.glb`.

## Where files go
| File | Folder | Why |
|---|---|---|
| `.blend` (your working file) | `art/source/` | Kept for editing later. The game ignores it. |
| `.glb` (the export) | `art/models/` | What the game loads. |
| Textures used by the model | packed into the `.glb` (default) | One file to move around. |

All of these go through Git LFS automatically. Keep textures at 2K or less where you can: free GitHub LFS storage is limited.

## Before exporting
- [ ] **Facing:** the character looks toward Blender's **Front view** (numpad 1), i.e. toward -Y.
- [ ] **Feet at the origin** (the little orange dot at 0,0,0), standing on the ground plane.
- [ ] **About 2 units tall** for a normal character (1 unit = 1 metre), and about 6 heads tall (sizes in `docs/CREATIVE_BRIEF.md`). Fine-tune later with `model_scale` in the fighter file.
- [ ] **Apply scale and rotation:** select all, Ctrl+A → All Transforms.
- [ ] **Materials:** simple Principled BSDF materials. Only **Base Color** (colour or texture) and **Emission** carry over; the game replaces the rest with its anime shading.

## Material name tricks
Name a material in Blender to change how the game treats it:

| Material name | Result |
|---|---|
| anything normal (`Skin`, `Cloth`) | Anime cel shading + thin coloured outline (default) |
| contains `glow` (`Blade_glow`, `Eyes_glow`) | Bright glowing material that blooms (swords, eyes, magic) |
| contains `nooutline` (`Hair_nooutline`) | Cel shaded, no outline (good for small details, faces) |
| ends with `_keep` (`Crystal_keep`) | Left exactly as exported |
| see-through (alpha blend) | Left as exported |

To turn the anime shading off for a whole model, untick **Toon Shading** in the fighter file.

## Animations (optional)
A model without animations works fine: the game already bobs, dashes and leaps fighters around.
If you animate, name the **Actions** like this (case doesn't matter, `Armature|attack` is fine):

| Action name | Plays when | If missing |
|---|---|---|
| `idle` | Always, on loop | Model stands still (the game still bobs it) |
| `attack` | Normal attack | Skipped |
| `ability` | Special ability | Uses `attack` |
| `ultimate` | Ultimate | Uses `ability`, then `attack` |
| `hit` | Taking damage while not attacking | Skipped |
| `death` | Dying (plays fully, then the model shrinks away) | Default squash |

Similar names also work: `slash`/`punch`/`shoot`/`cast` for attack, `skill`/`special` for ability, `hurt` for hit, `die`/`ko` for death.
Keep attacks short (0.3 to 0.6 s): the game moves the fighter during the attack, and a long animation gets cut off by the next one.

Tip: **Mixamo** (free) can auto-rig a character and give you ready-made animations; rename them to the names above. **VRoid Studio** (free) makes anime characters already rigged.

## Export
1. File → Export → **glTF 2.0**.
2. Format: **glTF Binary (.glb)**.
3. Include: tick **Selected Objects** if your file has extra stuff (lights, cameras, reference images).
4. Animation: ticked if you made animations.
5. Save into `art/models/` with a clear name, e.g. `art/models/kaito.glb`.

## Into the game
1. Open the project in Godot (it imports the new `.glb` by itself).
2. Open the fighter's file in `data/fighters/` (or the enemy's in `data/enemies/`).
3. Drag the `.glb` from the FileSystem panel onto **Model Scene** in the Inspector.
4. Adjust **Model Scale** and **Model Height** (where the health bar sits) until it looks right in a fight.
5. For an arena: drag it onto a world's **Arena Model** in `data/worlds/`. It gets the same anime shading (thinner outlines).
6. Run the health check, commit, push.

## When something looks off
| Problem | Fix |
|---|---|
| Faces the wrong way | Rotate it in Blender to face Front view (numpad 1), apply rotation, re-export |
| Tiny or giant | Apply scale in Blender, or change Model Scale |
| Floating or sunk into the floor | Move it so the feet sit at the origin, apply, re-export |
| Outline looks spiky or broken | Smooth shading (right click → Shade Smooth) and no duplicate vertices (Mesh → Clean Up → Merge by Distance) |
| Looks flat or all one colour | Check Base Color is set in Blender; or name the material `_keep` to see Blender's version |
| Animation doesn't play | Check the Action names above, and that Animation was ticked on export |
