class_name StoryChapterData
extends Resource
## A chapter of the story mode: a few stages in one place. Lives in res://data/story/.
## Stars are saved by `id` and stage number, so don't change `id` once players have it.

@export var id: String = ""
@export var display_name: String = "Chapter"
## What happens in this chapter. Empty shows a "to be written" note.
@export_multiline var intro: String = ""
## Which world button this chapter is under in the story menu (1 = World 1).
@export var story_world: int = 1
## Position in the whole story (low = first). Also the chapter number, counted from the first.
@export var order: int = 0
## Where it takes place: gives the look, the enemies and the boss.
@export var place: WorldData
## Stage 1 on Normal is as strong as this wave. See Story.WAVES_PER_STAGE for the next ones.
@export var start_wave: int = 1
@export var stages: Array[StoryStageData] = []
