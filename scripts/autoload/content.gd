extends Node
## Loads all game data from res://data/ at startup (autoloaded as "Content").
## Drop a new .tres into the right folder and it is in the game.

## A model named after a fighter's or enemy's id (kaito.vrm) is used without filling in model_scene.
const MODEL_DIR := "res://art/models"

const FIGHTER_DIR := "res://data/fighters"
const ENEMY_DIR := "res://data/enemies"
const WORLD_DIR := "res://data/worlds"
const BANNER_DIR := "res://data/banners"
const GEAR_DIR := "res://data/gear"
const TRAIT_DIR := "res://data/traits"
const ACHIEVEMENT_DIR := "res://data/achievements"
const DAILY_REWARD_DIR := "res://data/daily_rewards"
const QUEST_DIR := "res://data/quests"
const CODE_DIR := "res://data/codes"
const PET_DIR := "res://data/pets"
const SIGIL_DIR := "res://data/sigils"
const FOOD_DIR := "res://data/foods"
const TRINKET_DIR := "res://data/trinkets"
const EXPEDITION_DIR := "res://data/expeditions"
const STORY_DIR := "res://data/story"

var fighters: Dictionary = {}  # id -> FighterData
var enemies: Dictionary = {}   # id -> EnemyData
var worlds: Array = []         # WorldData, sorted by start_wave
var banners: Array = []        # BannerData (active only), sorted by order
var gear: Dictionary = {}      # id -> GearData
var traits: Dictionary = {}    # tag -> TraitData
var achievements: Array = []   # AchievementData, sorted by order
var daily_rewards: Array = []  # DailyRewardData, sorted by day
var quests: Dictionary = {}    # id -> QuestData
var codes: Array = []          # CodeData
var pets: Dictionary = {}      # id -> PetData
var sigils: Dictionary = {}    # id -> SigilData
var foods: Dictionary = {}     # id -> FoodData
var trinkets: Dictionary = {}  # id -> TrinketData
var expeditions: Array = []    # ExpeditionData, sorted by order
var chapters: Array = []       # StoryChapterData, sorted by order


func _ready() -> void:
	reload()


func reload() -> void:
	fighters = _by_id(_load_dir(FIGHTER_DIR))
	enemies = _by_id(_load_dir(ENEMY_DIR))
	for f in fighters.values() + enemies.values():
		_find_model(f)
	gear = _by_id(_load_dir(GEAR_DIR))
	worlds = _load_dir(WORLD_DIR)
	worlds.sort_custom(func(a, b): return a.start_wave < b.start_wave)
	banners = _load_dir(BANNER_DIR).filter(func(b): return b.active)
	banners.sort_custom(func(a, b): return a.order < b.order)
	traits.clear()
	for t in _load_dir(TRAIT_DIR):
		traits[t.tag] = t
	achievements = _load_dir(ACHIEVEMENT_DIR)
	achievements.sort_custom(func(a, b): return a.order < b.order)
	daily_rewards = _load_dir(DAILY_REWARD_DIR)
	daily_rewards.sort_custom(func(a, b): return a.day < b.day)
	quests = _by_id(_load_dir(QUEST_DIR))
	codes = _load_dir(CODE_DIR)
	pets = _by_id(_load_dir(PET_DIR))
	sigils = _by_id(_load_dir(SIGIL_DIR))
	foods = _by_id(_load_dir(FOOD_DIR))
	trinkets = _by_id(_load_dir(TRINKET_DIR))
	expeditions = _load_dir(EXPEDITION_DIR)
	expeditions.sort_custom(func(a, b): return a.order < b.order)
	chapters = _load_dir(STORY_DIR).filter(func(c): return c.place != null and not c.stages.is_empty())
	chapters.sort_custom(func(a, b): return a.order < b.order)
	if fighters.is_empty():
		push_error("No fighters found in %s" % FIGHTER_DIR)
	if worlds.is_empty():
		push_error("No worlds found in %s" % WORLD_DIR)


## Loads every .tres in a folder (exported builds rename them *.tres.remap).
func _load_dir(dir: String) -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file in DirAccess.get_files_at(dir):
		var fname: String = file.trim_suffix(".remap")
		if not fname.ends_with(".tres"):
			continue
		var res := load(dir + "/" + fname)
		if res:
			if "id" in res and res.id == "":
				res.id = fname.get_basename()
			out.append(res)
	return out


func _find_model(data: FighterData) -> void:
	for ending in ["vrm", "glb"]:
		var path := "%s/%s.%s" % [MODEL_DIR, data.id, ending]
		if data.model_scene == null and ResourceLoader.exists(path):
			data.model_scene = load(path)


func _by_id(list: Array) -> Dictionary:
	var d := {}
	for r in list:
		d[r.id] = r
	return d


# --- Queries --------------------------------------------------------------------

func fighter(id: String) -> FighterData:
	return fighters.get(id, null)


func summonable_of_rarity(rarity: int) -> Array:
	var out: Array = []
	for f in fighters.values():
		if f.rarity == rarity and f.summonable:
			out.append(f)
	return out


## The world a wave belongs to.
func world_for_wave(wave: int) -> WorldData:
	var current: WorldData = worlds[0] if not worlds.is_empty() else null
	for w in worlds:
		if wave >= w.start_wave:
			current = w
	return current


func world_index(world: WorldData) -> int:
	return worlds.find(world)


func gear_of_slot(slot: int) -> Array:
	return gear.values().filter(func(g): return g.slot == slot)
