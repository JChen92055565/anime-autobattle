extends Node
## Story mode (autoloaded as "Story"): chapters of stages in four difficulties, with
## stars, drops per stage, and auto-repeat / auto-next. The chapters are files in
## res://data/story/. The fights themselves run in Battle.
## Game saves this inside the main save file through to_save() and load_save().

## Stars, the auto setting or the chosen stage changed: the menus should redraw.
signal changed

enum Auto { OFF, REPEAT, NEXT }
const AUTO_NAMES := ["Off", "Repeat", "Next"]

# --- Difficulty knobs. Each list has one number per difficulty.
const DIFFICULTIES := ["Normal", "Hard", "Nightmare", "Abyss"]
const DIFFICULTY_COLORS := [Color(0.3, 0.7, 0.4), Color(0.9, 0.55, 0.2), Color(0.85, 0.25, 0.35), Color(0.6, 0.25, 0.9)]
## Enemies are as strong as this many waves further.
const EXTRA_WAVES := [0, 30, 60, 90]
const GEM_MULT := [1, 2, 3, 4]
## Chance in percent of each rarity (Rare..Mythic) when a stage drops gear.
const GEAR_ODDS := [[70.0, 23.5, 5.5, 1.0], [50.0, 36.0, 12.0, 2.0], [25.0, 45.0, 25.0, 5.0], [10.0, 40.0, 38.0, 12.0]]

# --- Stage knobs. Each list has one number per stage kind: Regular, Elite, Boss.
const WAVES_PER_STAGE := 3
## Groups of enemies per stage. The last group holds the elite or the boss.
const ROUNDS := 3
## Survivors heal this share of their HP between groups. The fallen stay down.
const ROUND_HEAL := 0.3
const ELITE_HP := 2.5
const ELITE_ATK := 1.25
const ELITE_SIZE := 1.35
## Winning within this many seconds of fighting earns the third star.
const STAR_SECONDS := [25.0, 25.0, 25.0]
const FIRST_CLEAR_GEMS := [5, 8, 20]
## Paid once, the first time a stage gets all three stars.
const THREE_STAR_GEMS := 5
const REPLAY_GEMS := [1, 1, 2]
## Chance that a win drops the stage's gear.
const GEAR_CHANCE := [0.15, 0.2, 0.4]
const SCROLL_SIZE := ["small", "medium", "large"]
const SCROLL_CHANCE := [0.2, 0.1, 0.05]
const MAX_STARS := 3
## Recommended power = the enemies' own power times this. Found by letting teams fight.
const POWER_FACTOR := 0.8

## The stage being fought, or the one fought last.
var difficulty := 0
var chapter := 0
var stage := 0
## What happens after a win.
var auto: int = Auto.OFF
## Stage key -> most stars earned in one win (see _key).
var stars: Dictionary = {}
## Stage key -> fastest win in seconds.
var best_times: Dictionary = {}


# --- Looking things up ----------------------------------------------------------------

func chapter_data(c: int) -> StoryChapterData:
	return Content.chapters[c]


func stage_data(c: int, s: int) -> StoryStageData:
	return chapter_data(c).stages[s]


func _key(d: int, c: int, s: int) -> String:
	return "%d/%s/%d" % [d, chapter_data(c).id, s]


## 0 = not beaten yet.
func stars_of(d: int, c: int, s: int) -> int:
	return int(stars.get(_key(d, c, s), 0))


## Fastest win in seconds, 0 = none.
func best_time(d: int, c: int, s: int) -> float:
	return float(best_times.get(_key(d, c, s), 0.0))


func chapter_stars(d: int, c: int) -> int:
	var total := 0
	for s in chapter_data(c).stages.size():
		total += stars_of(d, c, s)
	return total


func chapter_max_stars(c: int) -> int:
	return chapter_data(c).stages.size() * MAX_STARS


## "1-3"
func stage_number(c: int, s: int) -> String:
	return "%d-%d" % [c + 1, s + 1]


## "Hard 1-3" ("1-3" on Normal)
func stage_label(d: int, c: int, s: int) -> String:
	return ("" if d == 0 else DIFFICULTIES[d] + " ") + stage_number(c, s)


## The stage after this one as [difficulty, chapter, stage], or [] at the very end.
func after(d: int, c: int, s: int) -> Array:
	if s + 1 < chapter_data(c).stages.size():
		return [d, c, s + 1]
	if c + 1 < Content.chapters.size():
		return [d, c + 1, 0]
	if d + 1 < DIFFICULTIES.size():
		return [d + 1, 0, 0]
	return []


## The stage before this one, or [] at the very start.
func before(d: int, c: int, s: int) -> Array:
	if s > 0:
		return [d, c, s - 1]
	if c > 0:
		return [d, c - 1, chapter_data(c - 1).stages.size() - 1]
	if d > 0:
		var last := Content.chapters.size() - 1
		return [d - 1, last, chapter_data(last).stages.size() - 1]
	return []


## A stage opens when the one before it is beaten. A harder difficulty opens when
## the whole story is beaten on the one below.
func is_open(d: int, c: int, s: int) -> bool:
	var prev := before(d, c, s)
	return prev.is_empty() or stars_of(d, c, s) > 0 or stars_of(prev[0], prev[1], prev[2]) > 0


## The first stage that is open but not beaten yet, or the last one fought if all are done.
func next_to_beat() -> Array:
	var at := [0, 0, 0]
	while not at.is_empty():
		if stars_of(at[0], at[1], at[2]) == 0:
			return at
		at = after(at[0], at[1], at[2])
	return [difficulty, chapter, stage]


## The wave a stage is as strong as.
func stage_wave(d: int, c: int, s: int) -> int:
	return chapter_data(c).start_wave + s * WAVES_PER_STAGE + EXTRA_WAVES[d]


## A team power that should be enough to win.
func recommended_power(d: int, c: int, s: int) -> int:
	var w := stage_wave(d, c, s)
	var one := Battle.enemy_hp(w) * 0.2 + Battle.enemy_atk(w) * 4.0
	var kind := stage_data(c, s).kind
	var toughest: float = [1.0, ELITE_HP, 7.0][kind]
	return int(one * (Battle.enemy_count(w) + toughest - 1.0) * POWER_FACTOR)


# --- Drops ----------------------------------------------------------------------------

## The gear a stage can drop.
func stage_gear(c: int, s: int) -> Array:
	if stage_data(c, s).gear:
		return [stage_data(c, s).gear]
	var out: Array = []
	for other in chapter_data(c).stages:
		if other.gear and not out.has(other.gear):
			out.append(other.gear)
	return out


func replay_gems(d: int, kind: int) -> int:
	return REPLAY_GEMS[kind] * GEM_MULT[d]


## Paid once per stage and difficulty. The boss also gives gear.
func first_clear_gift(d: int, kind: int) -> GiftData:
	var gift := GiftData.new()
	gift.gems = FIRST_CLEAR_GEMS[kind] * GEM_MULT[d]
	if kind == StoryStageData.BOSS:
		gift.gear_rarity = Rarity.EPIC if d == 0 else Rarity.LEGENDARY
	return gift


## Rolls everything a win can drop. Gear announces itself, so only the rest is returned.
func _roll_drops(kind: int) -> Array[String]:
	var out: Array[String] = []
	var gear := stage_gear(chapter, stage)
	if not gear.is_empty() and randf() < GEAR_CHANCE[kind]:
		Game.drop_gear(gear.pick_random(), Rarity.roll(GEAR_ODDS[difficulty]))
	if randf() < SCROLL_CHANCE[kind]:
		out.append(Bag.add_scroll(SCROLL_SIZE[kind]))
	var place := chapter_data(chapter).place
	var pieces := Game.wave_fragments(kind == StoryStageData.BOSS)
	Game.add_fragments(place, pieces)
	out.append("%d %s Fragment%s" % [pieces, place.display_name, "" if pieces == 1 else "s"])
	return out


# --- Playing --------------------------------------------------------------------------

func choose(d: int, c: int, s: int) -> void:
	difficulty = d
	chapter = c
	stage = s
	changed.emit()


func cycle_auto() -> void:
	auto = (auto + 1) % Auto.size()
	changed.emit()
	Game.save_soon()


## Pays a win and keeps the stars. seconds: time spent fighting. fallen: heroes who fell.
## Returns {"stars": int, "record": bool, "prizes": Array of text}.
func stage_won(seconds: float, fallen: int, gold: int) -> Dictionary:
	var kind := stage_data(chapter, stage).kind
	var key := _key(difficulty, chapter, stage)
	var old := stars_of(difficulty, chapter, stage)
	var chapter_before := chapter_stars(difficulty, chapter)
	var earned := 1 + int(fallen == 0) + int(seconds <= STAR_SECONDS[kind])
	stars[key] = maxi(old, earned)
	var record: bool = best_time(difficulty, chapter, stage) == 0.0 or seconds < best_time(difficulty, chapter, stage)
	if record:
		best_times[key] = seconds

	var gift := first_clear_gift(difficulty, kind) if old == 0 else GiftData.new()
	gift.gems += replay_gems(difficulty, kind)
	gift.gold = gold
	if old < MAX_STARS and earned == MAX_STARS:
		gift.gems += THREE_STAR_GEMS
	var full := chapter_max_stars(chapter)
	if chapter_before < full and chapter_stars(difficulty, chapter) == full:
		gift.eggs = 1
	if kind == StoryStageData.BOSS:
		Rewards.count("bosses_beaten")
	var prizes: Array[String] = [Rewards.give(gift)]
	prizes.append_array(_roll_drops(kind))
	changed.emit()
	Game.save_soon()
	return {"stars": earned, "record": record, "prizes": prizes}


## After a win: picks what auto plays next. Returns false if it's time to stop.
func auto_continue() -> bool:
	if auto == Auto.REPEAT:
		return true
	var next := after(difficulty, chapter, stage)
	if auto == Auto.OFF or next.is_empty():
		return false
	choose(next[0], next[1], next[2])
	return true


# --- Save / load (called by Game) ------------------------------------------------------------

func to_save() -> Dictionary:
	return {"difficulty": difficulty, "chapter": chapter, "stage": stage, "auto": auto, "stars": stars, "best_times": best_times}


## Anything but a Dictionary means a new game or an older save: the story starts at 1-1.
func load_save(saved) -> void:
	var data: Dictionary = saved if typeof(saved) == TYPE_DICTIONARY else {}
	difficulty = clampi(int(data.get("difficulty", 0)), 0, DIFFICULTIES.size() - 1)
	chapter = clampi(int(data.get("chapter", 0)), 0, maxi(0, Content.chapters.size() - 1))
	stage = 0
	if not Content.chapters.is_empty():
		stage = clampi(int(data.get("stage", 0)), 0, chapter_data(chapter).stages.size() - 1)
	auto = clampi(int(data.get("auto", Auto.OFF)), 0, Auto.size() - 1)
	stars = {}
	var saved_stars: Dictionary = data.get("stars", {})
	for key in saved_stars:
		stars[str(key)] = clampi(int(saved_stars[key]), 0, MAX_STARS)
	best_times = {}
	var saved_times: Dictionary = data.get("best_times", {})
	for key in saved_times:
		best_times[str(key)] = float(saved_times[key])
	changed.emit()
