extends Node
## Everything countable you find while fighting (autoloaded as "Bag"): ore, XP
## scrolls, ingredients and cooked food. Also decides what normal waves drop.
## Gear lives in Game.inventory, and eggs and pets in Modes.

signal changed
## Something dropped; the text is ready to show.
signal found(text: String, color: Color)

# --- Drop chances in normal waves (1.0 = always)
const ORE_PER_WAVE := 1
const ORE_PER_BOSS := 5
## Per defeated enemy.
const SIGIL_TOKEN_CHANCE := 0.02
const SIGIL_TOKENS_PER_BOSS := 2
const EGG_CHANCE := 0.002
const SCROLL_CHANCE := {"small": 0.03, "medium": 0.006}
## Large scrolls only come from bosses.
const LARGE_SCROLL_BOSS_CHANCE := 0.02
const INGREDIENT_CHANCE := 0.3
const INGREDIENTS_PER_BOSS := 2
## How often an ingredient belongs to a Rare, Epic, Legendary or Mythic dish.
const INGREDIENT_WEIGHTS := [55.0, 30.0, 12.0, 3.0]

# --- XP scrolls: how much of the hero's current level each one fills.
const SCROLLS := {
	"small": {"name": "Small XP Scroll", "xp": 0.1, "rarity": Rarity.RARE},
	"medium": {"name": "Medium XP Scroll", "xp": 0.35, "rarity": Rarity.EPIC},
	"large": {"name": "Large XP Scroll", "xp": 1.0, "rarity": Rarity.LEGENDARY},
}

# --- Food
const FOOD_SECONDS := 3600.0
## Eating more of the same dish adds time, up to this much.
const FOOD_MAX_SECONDS := 5 * 3600.0

var ore := 0
## "small" / "medium" / "large" -> how many.
var scrolls: Dictionary = {}
## Ingredient name -> how many.
var ingredients: Dictionary = {}
## Food id -> how many are cooked.
var foods: Dictionary = {}
## The dish at work now ("" for none) and how long it still lasts while you play.
var active_food := ""
var food_left := 0.0


func _process(delta: float) -> void:
	if active_food == "":
		return
	food_left -= delta / maxf(Engine.time_scale, 0.001)  # real seconds, also at 3x speed
	if food_left <= 0.0:
		active_food = ""
		food_left = 0.0
		# The team keeps the bonus until it next comes out, so a Boss Rush never restarts.
		changed.emit()


func _add(where: Dictionary, key: String, amount: int) -> void:
	where[key] = int(where.get(key, 0)) + amount


func add_ore(amount: int) -> void:
	ore += amount
	changed.emit()


# --- Drops ----------------------------------------------------------------------------

func on_enemy_defeated() -> void:
	if randf() < SIGIL_TOKEN_CHANCE:
		Sigils.add_tokens(1)
		found.emit("+1 Sigil Token", Color(0.75, 0.6, 1.0))


## Game calls this for every normal wave you win.
func on_wave_won(boss: bool) -> void:
	ore += ORE_PER_BOSS if boss else ORE_PER_WAVE
	for size in SCROLL_CHANCE:
		if randf() < SCROLL_CHANCE[size]:
			_find_scroll(size)
	if randf() < EGG_CHANCE:
		Modes.add_eggs(1)
		found.emit("PET EGG! Hatch it in Pets", UIKit.GOLD)
	if boss:
		Sigils.add_tokens(SIGIL_TOKENS_PER_BOSS)
		if randf() < LARGE_SCROLL_BOSS_CHANCE:
			_find_scroll("large")
		for i in INGREDIENTS_PER_BOSS:
			_find_ingredient()
	elif randf() < INGREDIENT_CHANCE:
		_find_ingredient()
	changed.emit()


## Gives one XP scroll and returns its name (story stages drop them).
func add_scroll(size: String) -> String:
	_add(scrolls, size, 1)
	changed.emit()
	return "1 " + str(SCROLLS[size]["name"])


func _find_scroll(size: String) -> void:
	_add(scrolls, size, 1)
	found.emit("+1 %s" % SCROLLS[size]["name"], Rarity.color_of(SCROLLS[size]["rarity"]).lightened(0.3))


func _find_ingredient() -> void:
	var rarity := Rarity.roll(INGREDIENT_WEIGHTS)
	var dishes := Content.foods.values().filter(func(f): return f.rarity == rarity)
	if dishes.is_empty():
		return
	var item: String = dishes.pick_random().ingredients.pick_random()
	_add(ingredients, item, 1)
	found.emit("+1 %s" % item, Rarity.color_of(rarity).lightened(0.3))


# --- XP scrolls -----------------------------------------------------------------------

func scroll_count(size: String) -> int:
	return int(scrolls.get(size, 0))


func use_scroll(uid: int, size: String) -> bool:
	if scroll_count(size) <= 0 or Game.entry(uid).is_empty():
		return false
	_add(scrolls, size, -1)
	Game.add_xp(uid, SCROLLS[size]["xp"])
	changed.emit()
	return true


# --- Kitchen --------------------------------------------------------------------------

func ingredient_count(item: String) -> int:
	return int(ingredients.get(item, 0))


func food_count(id: String) -> int:
	return int(foods.get(id, 0))


## How many of this dish you have the ingredients for.
func can_cook(f: FoodData) -> int:
	var most := 999
	for i in f.ingredients.size():
		most = mini(most, ingredient_count(f.ingredients[i]) / f.amounts[i])
	return most


func cook(f: FoodData, times := 1) -> bool:
	if times < 1 or can_cook(f) < times:
		return false
	for i in f.ingredients.size():
		_add(ingredients, f.ingredients[i], -f.amounts[i] * times)
	_add(foods, f.id, times)
	changed.emit()
	Game.save_soon()
	return true


## Starts a dish, or adds time if it is already the active one. Another dish replaces it.
func eat(id: String) -> bool:
	if food_count(id) <= 0 or (active_food == id and food_left >= FOOD_MAX_SECONDS - 1.0):
		return false
	_add(foods, id, -1)
	if active_food == id:
		food_left = minf(food_left + FOOD_SECONDS, FOOD_MAX_SECONDS)
	else:
		active_food = id
		food_left = FOOD_SECONDS
		Game.team_changed.emit()  # the fighters' stats changed
	changed.emit()
	Game.save_soon()
	return true


## The active dish's bonus as fractions (0.05 = +5%).
func food_bonus() -> Dictionary:
	var f: FoodData = Content.foods.get(active_food, null)
	if f == null:
		return {"atk": 0.0, "hp": 0.0, "speed": 0.0, "crit": 0.0, "gold": 0.0}
	return {"atk": f.atk / 100.0, "hp": f.hp / 100.0, "speed": f.speed / 100.0, "crit": f.crit / 100.0, "gold": f.gold / 100.0}


# --- Save / load (called by Game) ------------------------------------------------------------

func to_save() -> Dictionary:
	return {"ore": ore, "scrolls": scrolls, "ingredients": ingredients, "foods": foods, "active_food": active_food, "food_left": food_left}


func load_save(saved) -> void:
	var data: Dictionary = saved if typeof(saved) == TYPE_DICTIONARY else {}
	ore = int(data.get("ore", 0))
	scrolls = _counts(data.get("scrolls", {}))
	ingredients = _counts(data.get("ingredients", {}))
	foods = _counts(data.get("foods", {}))
	active_food = str(data.get("active_food", ""))
	food_left = float(data.get("food_left", 0.0))
	if not Content.foods.has(active_food):
		active_food = ""
	changed.emit()


## JSON turns numbers into decimals, so turn them back.
func _counts(from: Dictionary) -> Dictionary:
	var out := {}
	for key in from:
		out[str(key)] = int(from[key])
	return out
