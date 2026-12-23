# VRoid Studio → game

How to make a hero in VRoid Studio (free) and put them in the game. No rigging or animating:
the game already has shared idle, sword, punch, magic, gun, hit and death animations.

## Make the hero
- **Proportions:** about 6 heads tall (`docs/CREATIVE_BRIEF.md`). VRoid's starting bodies have smaller heads and shorter legs than that, so make the head a bit bigger and the legs a bit longer. For a hero of 175 cm: head about 29 cm from chin to crown, legs about 80 cm up to the crotch.
- **Height:** 175 cm becomes 2 units, the normal size in the game. Shorter and taller heroes keep their difference. In the Body tab, "Show height plane" shows the height.
- **Readable from far away:** one clear hair shape, one main colour, bold shapes on the outfit. Small details disappear in a fight.
- **Own design:** VRoid heroes quickly look alike. Give each one their own hair, outfit and colours, and never copy an existing character.
- **Items from others** (BOOTH and similar): check that the license allows games *and* sharing the file, because this repository is public. VRoid's own presets without special terms are fine: https://vroid.com/en/studio/guidelines
- **No weapon needed.** The game puts a simple placeholder weapon in the hand until there is one from Blender.

Always save the VRoid project (`.vroid`) too. A `.vrm` can't be opened for editing again. Keep the `.vroid` in your own backup, not in Git.

## Export
1. Export as VRM (top right in VRoid Studio).
2. Leave **Delete transparent meshes** ticked. Leave the other reductions as they are, and don't combine materials: the game recognises skin, face and hair by their material names.
3. Pick **VRM 1.0**. 0.0 works too.
4. Fill in a name and creator (the file is public, so a nickname is fine).
5. Around 20 MB is normal. If it is above 40 MB, lower the texture size.

## Into the game
1. Save the file as `art/models/<id>.vrm`, with the `id` from the fighter's file. Kaito is `art/models/kaito.vrm`.
2. Open the project in Godot once, so it imports the file.
3. Play. The game finds the model by its name; nothing to fill in.
4. Run the health check, commit the `.vrm` **and** the `.vrm.import` next to it, push.

You can tune the hero in their file in `data/fighters/`, under Look:

| Field | What it does |
|---|---|
| Moves | Fighting style. Auto: Melee = Sword (Beast = Fists), Ranged and Healer = Magic |
| Weapon Scene | The hero's own weapon (`.glb` from Blender): handle at 0,0,0, pointing up (Z) |
| Stand In Weapon | Off = empty hands |
| Model Scale | 1 = as made in VRoid |
| Offhand Scene | Something for the left hand, like Vael's shield |
| Ultimate Scene | The cutscene of the ultimate (`docs/PLAYBOOK.md`) |
| Toon Shading | Off = VRoid's own shading instead of the game's |

## Models in the game
| File | Made from | License |
|---|---|---|
| `kaito.vrm` (stand-in) | HairSample_Male by VRoid Project (pixiv), changed by Claude: bigger head, new colours, coat tails, scarf, belt, boots, shoulder guard | CC0: free to use, sell and share, no credit needed ([pixiv's list](https://vroid.pixiv.help/hc/en-us/articles/4402614652569-Do-VRoid-Studio-s-sample-models-come-with-conditions-of-use)) |
| `kuroha.vrm`, `gravemaw.vrm`, `vael.vrm` | `kaito.vrm`, then built by `tools/hero_builder/`: new clothes, armour, hair, faces, colours | CC0: free to use, sell and share, no credit needed |
| `shirabi.vrm` | HairSample_Female by VRoid Project (pixiv), from [OpenGameArt](https://opengameart.org/content/vroid-studio-cc0-models), then built the same way | CC0: free to use, sell and share, no credit needed |
| `weapons/*.glb` | Made from scratch by `tools/hero_builder/` | Ours |

The stand-in was changed as a `.vrm`, so there is no `.vroid` project for it. To replace it, export your own hero over `kaito.vrm`.

## Still placeholder
- **Weapons:** simple shapes, except for the four Secret heroes with their own look. Shields, banners and lanterns of support heroes are not shown on VRoid heroes yet.
- **Bows:** archers use the magic animation; the free library has no bow animation.
- **Abilities and ultimates** reuse the attack animations, a little slower. Only heroes with an Ultimate Scene have their own.
- **Awakened look:** the glowing ring, like everyone else.

## How it works (for code)
- `addons/vrm` and `addons/Godot-MToon-Shader` are the importer: https://github.com/V-Sekai/godot-vrm, version 2.0.1, commit `e15199f` (MIT). Don't edit them. They import `.vrm` files and move the bouncy hair and clothes.
- `scripts/vfx/hero_model.gd` (`HeroModel`) sets up every `model_scene`: size, shading, animations, weapon. The table `MOVES` says which clip plays when, and when the blow lands.
- `ModelKit` swaps VRoid's materials for the game's toon shading. The anime look (Genshin-style) is tuned by the constants at the top of `scripts/vfx/model_kit.gd`: hard light/shadow edge (`VROID_BAND`), shadow tints for skin and clothes, outline width in pixels (`VROID_LINE`), plus a sun-side rim light, softer self-shadows, a little fill light and no fog on heroes.
- `art/animations/hero_moves.tres` holds the animations: Quaternius' Universal Animation Library, Standard version (CC0): https://quaternius.com/packs/universalanimationlibrary.html

### Heroes built by script
`tools/hero_builder/` puts clothes, armour, hair and tails on a CC0 VRoid body and makes the weapon. `kit.py` has the shapes, `clothes.py` and `armor.py` the parts several heroes share, and each hero has their own file. It needs Python with numpy and Pillow:

`python tools/hero_builder/kuroha.py art/models/kaito.vrm art/models`

Shirabi starts from the female sample (link in the table above) instead of `kaito.vrm`.

`art/animations/secret_moves.tres` holds the moves made for this game (styles Blade, Crusher, Guard and Fan). They are written as poses in `tools/build_secret_moves.gd`.

### Adding animations
Any humanoid animation file works, also for Blender models with Godot's humanoid bone names.
1. Put the `.glb` or `.fbx` in the project, double-click it, pick its Skeleton3D, and set Retarget → Bone Map to a new BoneMap with SkeletonProfileHumanoid. Check that every bone is mapped. Untick Animation → Remove Immutable Tracks. Reimport.
2. Add the clip names to `CLIPS` in `tools/build_hero_moves.gd` and run it (the command is at the top of that file). Clips already in the library stay.
3. Use them in `HeroModel.MOVES`. Remove the source file from the project again.

**Mixamo:** its animations may be used in games, but the files themselves may not be handed out. This repository is public, so don't commit Mixamo files, and don't add their clips to `hero_moves.tres`.
