class_name StageView
## Where everyone stands in a fight, and where the camera is. Each entry in LIST is
## one choice under Settings > Game > Battle view. To try a new one: copy an entry,
## change the numbers, and add its name to "battle_view" in options.gd.
##
## +X is toward the enemies, +Z is toward the camera. Slots are in the order of
## Game.SLOT_NAMES: Front Left, Front Right, Back Left, Back Right. Keep the front
## two closer to the middle (smaller X) than the back two: enemies attack those first.

## team, enemy: the four spots of each side. boss: where a boss stands alone.
## camera, look_at, fov: the camera (a small fov is a zoom lens, so far heroes stay big).
## turn: how far fighters turn from the enemy toward the camera, in degrees.
const LIST := [
	# Classic: two rows, seen from above.
	{
		"team": [Vector3(-2.2, 0, -1.5), Vector3(-2.2, 0, 1.5), Vector3(-4.3, 0, -1.5), Vector3(-4.3, 0, 1.5)],
		"enemy": [Vector3(2.2, 0, -1.5), Vector3(2.2, 0, 1.5), Vector3(4.3, 0, -1.5), Vector3(4.3, 0, 1.5)],
		"boss": Vector3(3.3, 0, 0),
		"camera": Vector3(0, 4.0, 9.2), "look_at": Vector3(0, 1.1, 0), "fov": 44.0, "turn": 40.0,
	},
	# Showcase: a zigzag, so nobody stands in front of anybody else.
	{
		"team": [Vector3(-2.6, 0, -1.7), Vector3(-1.1, 0, 1.0), Vector3(-4.9, 0, -1.7), Vector3(-3.2, 0, 1.0)],
		"enemy": [Vector3(2.6, 0, -1.7), Vector3(1.1, 0, 1.0), Vector3(4.9, 0, -1.7), Vector3(3.2, 0, 1.0)],
		"boss": Vector3(2.3, 0, 0),
		"camera": Vector3(0.0, 4.1, 11.2), "look_at": Vector3(0.0, 1.45, 0), "fov": 31.0, "turn": 50.0,
	},
	# Heroes first: the camera stands on the heroes' side, so they are the biggest.
	{
		"team": [Vector3(-2.2, 0, -0.6), Vector3(-0.75, 0, 1.5), Vector3(-4.6, 0, -0.6), Vector3(-2.9, 0, 1.5)],
		"enemy": [Vector3(2.85, 0, -3.0), Vector3(1.1, 0, -1.2), Vector3(5.6, 0, -3.0), Vector3(3.5, 0, -1.2)],
		"boss": Vector3(2.7, 0, -1.6),
		"camera": Vector3(-0.4, 3.4, 10.0), "look_at": Vector3(-0.2, 1.3, 0), "fov": 34.0, "turn": 55.0,
	},
	# Low angle: the camera near the ground, looking up at everyone.
	{
		"team": [Vector3(-2.65, 0, -1.5), Vector3(-1.1, 0, 0.8), Vector3(-4.9, 0, -1.5), Vector3(-3.2, 0, 0.8)],
		"enemy": [Vector3(2.65, 0, -1.5), Vector3(1.1, 0, 0.8), Vector3(4.9, 0, -1.5), Vector3(3.2, 0, 0.8)],
		"boss": Vector3(2.3, 0, 0),
		"camera": Vector3(0.0, 0.7, 9.6), "look_at": Vector3(0.0, 1.65, 0), "fov": 38.0, "turn": 50.0,
	},
]


## The view picked in Settings.
static func current() -> Dictionary:
	return LIST[Options.num("battle_view")]
