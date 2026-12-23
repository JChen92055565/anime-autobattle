extends TestCase
## Story mode: which stages are open, stars, prizes and auto-next.


func test_stages_open_one_by_one() -> void:
	check(Story.is_open(0, 0, 0), "the first stage is open")
	var at := [0, 0, 0]
	var count := 0
	while not at.is_empty():
		count += 1
		check(Story.is_open(at[0], at[1], at[2]), "%s opens after the one before it" % Story.stage_label(at[0], at[1], at[2]))
		equal(Story.next_to_beat(), at, "next stage to beat")
		var next := Story.after(at[0], at[1], at[2])
		if not next.is_empty():
			check(not Story.is_open(next[0], next[1], next[2]), "%s is still closed" % Story.stage_label(next[0], next[1], next[2]))
			equal(Story.before(next[0], next[1], next[2]), at, "the stage before the next one")
		Story.stars[Story._key(at[0], at[1], at[2])] = 1
		at = next
	var stages := 0
	for chapter in Content.chapters:
		stages += chapter.stages.size()
	equal(count, stages * Story.DIFFICULTIES.size(), "stages from start to end")


func test_harder_stages_are_stronger() -> void:
	for c in Content.chapters.size():
		for s in Story.chapter_data(c).stages.size():
			for d in range(1, Story.DIFFICULTIES.size()):
				check(Story.stage_wave(d, c, s) > Story.stage_wave(d - 1, c, s), "%s is harder than one difficulty lower" % Story.stage_label(d, c, s))
				check(Story.recommended_power(d, c, s) > Story.recommended_power(d - 1, c, s), "%s recommends more power" % Story.stage_label(d, c, s))


func test_first_clear_pays_once() -> void:
	var kind := Story.stage_data(0, 0).kind
	var replay := Story.replay_gems(0, kind)
	equal(_gems_from_win(1000.0, 1), Story.first_clear_gift(0, kind).gems + replay, "gems for the first win")
	equal(_gems_from_win(1000.0, 1), replay, "gems for the second win")
	equal(_gems_from_win(1.0, 0), replay + Story.THREE_STAR_GEMS, "gems for the first three-star win")
	equal(_gems_from_win(1.0, 0), replay, "gems after that")


func _gems_from_win(seconds: float, fallen: int) -> int:
	var before := Game.gems
	Story.stage_won(seconds, fallen, 0)
	return Game.gems - before


func test_stars() -> void:
	var slow := 100000.0
	equal(Story.stage_won(slow, 1, 0)["stars"], 1, "stars for a slow win with a fallen hero")
	equal(Story.stage_won(slow, 0, 0)["stars"], 2, "stars for a slow win without losses")
	equal(Story.stage_won(1.0, 0, 0)["stars"], 3, "stars for a fast win without losses")
	Story.stage_won(slow, 1, 0)
	equal(Story.stars_of(0, 0, 0), 3, "the best result is kept")
	equal(Story.best_time(0, 0, 0), 1.0, "the fastest time is kept")


func test_a_full_chapter_gives_one_egg() -> void:
	var eggs := Modes.eggs
	for round_number in 2:
		for s in Story.chapter_data(0).stages.size():
			Story.choose(0, 0, s)
			Story.stage_won(1.0, 0, 0)
	equal(Modes.eggs - eggs, 1, "eggs for all stars in a chapter")


func test_auto_play() -> void:
	Story.auto = Story.Auto.OFF
	check(not Story.auto_continue(), "off: stops after a win")
	Story.auto = Story.Auto.REPEAT
	check(Story.auto_continue() and Story.stage == 0, "repeat: same stage again")
	Story.auto = Story.Auto.NEXT
	check(Story.auto_continue(), "next: goes on")
	equal([Story.difficulty, Story.chapter, Story.stage], Story.after(0, 0, 0), "next: the stage after it")
	var chapter := Content.chapters.size() - 1
	Story.choose(Story.DIFFICULTIES.size() - 1, chapter, Story.chapter_data(chapter).stages.size() - 1)
	check(not Story.auto_continue(), "next: stops at the very end")
