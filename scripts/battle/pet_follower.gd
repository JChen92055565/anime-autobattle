class_name PetFollower
extends Node3D
## The active pet, floating beside the team. Only for looks: its bonus is added
## in Game.combat_stats(). Draws a round placeholder unless the pet has a model.

const HOME := Vector3(-3.3, 1.3, 2.7)

var data: PetData
var _time := 0.0


func _ready() -> void:
	position = HOME
	rotation.y = -deg_to_rad(130.0)  # same three-quarter view as the team
	if data.model_scene:
		var model := data.model_scene.instantiate()
		add_child(model)
		if model is Node3D:
			(model as Node3D).scale = Vector3.ONE * data.model_scale
			(model as Node3D).rotation.y = PI  # glTF models face +Z
		ModelKit.toonify(model)
	else:
		_build_placeholder()


func _process(delta: float) -> void:
	_time += delta
	position.y = HOME.y + sin(_time * 2.2) * 0.14
	rotation.z = sin(_time * 1.6) * 0.08


## Faces -Z, like the fighters.
func _build_placeholder() -> void:
	var skin := VFX.toon(data.body_color)
	var trim := VFX.toon(data.accent_color, 0.4)
	var dark := VFX.toon(Color(0.05, 0.03, 0.08), 0.0, false)
	_ball(skin, Vector3.ZERO, Vector3(0.36, 0.33, 0.34))
	for side in [-1.0, 1.0]:
		_ball(dark, Vector3(0.13 * side, 0.05, -0.31), Vector3(0.055, 0.08, 0.04))
		_ball(trim, Vector3(0.2 * side, 0.32, 0.02), Vector3(0.08, 0.16, 0.06))  # ears
		_ball(trim, Vector3(0.38 * side, 0.0, 0.08), Vector3(0.14, 0.05, 0.1))  # fins
	_ball(trim, Vector3(0, 0.04, 0.38), Vector3(0.1, 0.1, 0.16))  # tail


func _ball(mat: Material, pos: Vector3, size: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = size
	add_child(mi)
