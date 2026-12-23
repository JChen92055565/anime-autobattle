class_name StoryStageData
extends Resource
## One stage of a story chapter. Lives inside a chapter's .tres (data/story/).

@export var display_name: String = "Stage"
## A line of story shown before the fight. Empty shows a "to be written" note.
@export_multiline var story: String = ""
## Elite stages end with a bigger, tougher enemy. Boss stages end with the world's boss.
@export_enum("Regular", "Elite", "Boss") var kind: int = 0
## The gear only this stage drops. Empty = any gear of the chapter (used for bosses).
@export var gear: GearData

const REGULAR := 0
const ELITE := 1
const BOSS := 2
