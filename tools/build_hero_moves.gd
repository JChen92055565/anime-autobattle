extends SceneTree
## Rebuilds art/animations/hero_moves.tres, the animations that all heroes share.
## You only need this to add more clips to it. Steps are in docs/VROID.md.
##   godot --headless --path . -s tools/build_hero_moves.gd -- res://path/to/animations.glb
## The file must be imported with a humanoid Bone Map, so its bones have Godot's names.

const OUT := "res://art/animations/hero_moves.tres"
## The clips to keep. The free library has 45; these are the ones a fight can use.
const CLIPS := [
	"Idle", "Sword_Idle", "Sword_Attack", "Punch_Jab", "Punch_Cross",
	"Spell_Simple_Idle", "Spell_Simple_Shoot", "Pistol_Idle", "Pistol_Shoot",
	"Hit_Chest", "Death01", "Dance",
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Give the imported animation file, e.g. -- res://moves.glb")
		quit(1)
		return
	var scene: Node = (load(args[0]) as PackedScene).instantiate()
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var library := AnimationLibrary.new()
	if ResourceLoader.exists(OUT):  # keep the clips that are there already
		library = load(OUT)
	for clip in CLIPS:
		if not player.has_animation(clip):
			continue
		if library.has_animation(clip):
			library.remove_animation(clip)
		library.add_animation(clip, _clean(player.get_animation(clip)))
	print("Saved ", library.get_animation_list(), " error: ", ResourceSaver.save(library, OUT))
	scene.free()
	quit()


## A copy without the tracks that heroes have no bone for.
func _clean(source: Animation) -> Animation:
	var clip: Animation = source.duplicate(true)
	var humanoid := SkeletonProfileHumanoid.new()
	for t in range(clip.get_track_count() - 1, -1, -1):
		var bone := clip.track_get_path(t).get_concatenated_subnames()
		if bone == "Root" or humanoid.find_bone(bone) < 0:
			clip.remove_track(t)
	return clip
