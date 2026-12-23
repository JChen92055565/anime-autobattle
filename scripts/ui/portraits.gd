class_name Portraits
extends Node
## Takes a picture of each fighter for the menus: builds their 3D body in a small
## hidden scene and photographs it. Fighters with a finished Blender model get
## their picture the same way, so new art shows up in the menus by itself.

## Picture size in pixels.
const SIZE := 256
## Head and shoulders. Move the camera back for more of the body.
const CAMERA_POS := Vector3(-0.45, 1.82, -2.25)
const CAMERA_LOOK := Vector3(0, 1.74, 0)
const CAMERA_FOV := 19.0
## Where the middle of the head goes, and how far that is above a model's head bone.
const HEAD_SPOT := Vector3(0, 1.79, 0)
const NECK_TO_FACE := 0.11

static var _textures := {}   # fighter id -> ImageTexture
static var _waiting: Array[FighterData] = []

var _view: SubViewport
var _stage: Node3D


## The fighter's picture. It starts empty and fills in by itself a moment later.
static func of(data: FighterData) -> ImageTexture:
	if not _textures.has(data.id):
		var empty := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		_textures[data.id] = ImageTexture.create_from_image(empty)
		_waiting.append(data)
	return _textures[data.id]


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return  # nothing can be drawn there
	_build_studio()
	_take_pictures()


func _build_studio() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(SIZE, SIZE)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.9)
	env.ambient_light_energy = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 205, 0)
	light.light_energy = 0.75
	_view.add_child(light)

	var camera := Camera3D.new()
	camera.fov = CAMERA_FOV
	_view.add_child(camera)
	camera.look_at_from_position(CAMERA_POS, CAMERA_LOOK)
	camera.make_current()


## One fighter per turn, so opening a menu never stutters.
func _take_pictures() -> void:
	while is_inside_tree():
		if _waiting.is_empty():
			await get_tree().process_frame
			continue
		var data: FighterData = _waiting.pop_front()
		_put_on_stage(data)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		(_textures[data.id] as ImageTexture).update(_photo())


func _put_on_stage(data: FighterData) -> void:
	if _stage:
		_stage.free()
	_stage = Node3D.new()
	_view.add_child(_stage)
	if data.model_scene == null:
		StandIn.build(_stage, data, false, data.role != 2 and data.ability_mult >= Fighter.HEAVY_MULT)
		return
	var built := HeroModel.build(_stage, data)
	if HeroModel.play(built["anim"], built["moves"], "portrait") > 0.0:
		(built["anim"] as AnimationPlayer).advance(0.2)  # out of the stiff T-pose
	var skeleton := HeroModel.human_skeleton(built["model"])
	if skeleton:  # heroes differ in height, so bring the head to where the camera looks
		var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
		_stage.position = HEAD_SPOT - (head.origin + Vector3(0, NECK_TO_FACE, 0))


func _photo() -> Image:
	var image := _view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image
