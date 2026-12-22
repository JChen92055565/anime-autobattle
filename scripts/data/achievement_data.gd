class_name AchievementData
extends Resource
## A lifetime goal that pays gems. Lives in res://data/achievements/.
## Each goal in `goals` is one tier, paid once with the matching number in `gems`.

@export var id: String = ""
@export var display_name: String = ""
## Shown to the player. %s becomes the current tier's goal, e.g. "Reach wave %s".
@export var description: String = ""
## What is counted. See Rewards.value() for the full list.
@export_enum("best_wave", "summons", "unique_fighters", "waves_cleared", "bosses_beaten", "enemies_defeated", "gear_found", "fighters_awakened", "levels_gained", "ultimates_used", "quests_done") var counter: String = "waves_cleared"
## Rising goals, one per tier, e.g. [10, 25, 50].
@export var goals: Array[int] = [10]
## Gems for each tier. Must be the same length as `goals`.
@export var gems: Array[int] = [10]
## Position in the list (low = first).
@export var order: int = 0
