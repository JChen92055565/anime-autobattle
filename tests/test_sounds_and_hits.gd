extends TestCase
## Sounds and hit effects: every sound the code asks for exists, and every kind of hit has
## a sound and a flash.


## Finds Sfx.play("name") in all scripts, so a typo or a deleted file is noticed.
func test_every_sound_exists() -> void:
	var regex := RegEx.create_from_string("Sfx\\.play\\(([^)]*)")
	var name_regex := RegEx.create_from_string("\"([a-z_0-9]+)\"")
	var found := 0
	for path in _scripts("res://scripts"):
		for call in regex.search_all(FileAccess.get_file_as_string(path)):
			for word in name_regex.search_all(call.get_string(1)):
				found += 1
				check(not Sfx.variants(word.get_string(1)).is_empty(), "%s plays \"%s\", which has no file" % [path.get_file(), word.get_string(1)])
	check(found > 0, "the scripts play sounds")
	for sound in Fighter.HIT_SOUNDS.values():
		check(not Sfx.variants(sound).is_empty(), "hit sound %s has a file" % sound)


func test_every_fighter_has_a_hit_sound() -> void:
	for data in Content.fighters.values() + Content.enemies.values():
		check(Fighter.HIT_SOUNDS.has(HitFX.kind_of(data)), "%s has a hit sound" % data.id)


func test_hits_clean_up_after_themselves() -> void:
	var stage := Node3D.new()
	add_child(stage)
	for kind in HitFX.Kind.values():
		HitFX.play(stage, Vector3.ZERO, Color.WHITE, kind, true)
	check(stage.get_child_count() > 0, "hits show something")
	await get_tree().create_timer(1.5).timeout
	equal(stage.get_child_count(), 0, "effects left behind")
	stage.queue_free()


func test_minimal_effects_shows_no_flash() -> void:
	var stage := Node3D.new()
	add_child(stage)
	Game.settings["effects"] = 0
	HitFX.play(stage, Vector3.ZERO, Color.WHITE, HitFX.Kind.SLASH, true)
	equal(stage.get_child_count(), 0, "effects with Battle effects on Minimal")
	stage.queue_free()


func _scripts(folder: String) -> Array:
	var all := []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			all.append(folder + "/" + file)
	for sub in DirAccess.get_directories_at(folder):
		all.append_array(_scripts(folder + "/" + sub))
	return all
