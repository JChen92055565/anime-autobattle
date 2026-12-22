extends Node3D
## Builds the scene: environment and lighting, camera, arena, battle and HUD.

## Optional: a finished arena from Blender (.glb). Replaces the placeholder arena.
@export var arena_model: PackedScene

var camera: Camera3D
var battle: Battle
var hud: HUD
var _shake := 0.0
var _cam_base := Vector3(0, 3.9, 8.6)
var _cam_target := Vector3(0, 1.1, 0)
var _time := 0.0


func _ready() -> void:
	_build_environment()
	_build_lights()
	_build_camera()
	if arena_model:
		add_child(arena_model.instantiate())
	else:
		add_child(Arena.new())

	battle = Battle.new()
	add_child(battle)
	battle.hit_landed.connect(_on_hit_landed)
	battle.ability_used.connect(_on_ability_used)

	hud = HUD.new()
	add_child(hud)
	hud.setup(self, battle)

	battle.restart()
	_handle_dev_args()


## Dev helper: `godot --path . -- --test --shot=C:/out.png [--shot-delay=4] [--summon]`
## saves a screenshot and quits. --summon does a free x10 summon first.
func _handle_dev_args() -> void:
	var shot := ""
	var delay := 4.0
	var summon := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		elif a.begins_with("--shot-delay="):
			delay = float(a.trim_prefix("--shot-delay="))
		elif a == "--summon":
			summon = true
		elif a == "--open-team":
			hud.team_panel.open.call_deferred(0)
		elif a == "--fill-team":
			Game.add_gold(Game.SUMMON_COST * 3)
			Game.summon(3)
	if shot == "":
		return
	if summon:
		await get_tree().create_timer(0.5).timeout
		Game.add_gold(Game.SUMMON_10_COST)
		hud._on_summon(10)
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


func _process(delta: float) -> void:
	_time += delta
	# Slow idle drift so the scene never looks frozen, plus shake on hits.
	var drift := Vector3(sin(_time * 0.15) * 0.4, sin(_time * 0.21) * 0.1, 0)
	camera.position = _cam_base + drift
	camera.look_at(_cam_target, Vector3.UP)
	if _shake > 0.0:
		camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.25
		camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.25
		_shake = move_toward(_shake, 0.0, delta * 2.5)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.keycode == KEY_F9:
			Game.reset_save()
			hud.toast("Save wiped. Fresh start.")
		elif key.keycode == KEY_F11:
			var mode := DisplayServer.window_get_mode()
			if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _on_hit_landed(big: bool, by_enemy: bool) -> void:
	if big:
		shake(0.6 if not by_enemy else 0.4)
	else:
		shake(0.08)


func _on_ability_used(f: Fighter) -> void:
	if not f.is_enemy:
		hud.show_ability(f)


# --- Scene setup ----------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.04, 0.03, 0.12)
	sky_mat.sky_horizon_color = Color(0.75, 0.3, 0.4)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = Color(0.35, 0.18, 0.3)
	sky_mat.ground_bottom_color = Color(0.06, 0.04, 0.12)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.42, 0.7)
	env.ambient_light_energy = 0.35

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0

	# Bloom: makes abilities, crystals and runes glow.
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5

	env.ssil_enabled = true

	# Distance haze plus light shafts through volumetric fog.
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.4, 0.65)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.25
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.9, 0.8, 1.0)
	env.volumetric_fog_emission = Color(0.05, 0.03, 0.1)

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.12

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.72)
	sun.light_energy = 1.5
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.light_volumetric_fog_energy = 1.5
	add_child(sun)

	# Cool back light for anime-style rim highlights.
	var back := DirectionalLight3D.new()
	back.light_color = Color(0.55, 0.7, 1.0)
	back.light_energy = 0.35
	back.rotation_degrees = Vector3(-25, 150, 0)
	add_child(back)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 44.0
	camera.position = _cam_base
	add_child(camera)
	camera.look_at(_cam_target, Vector3.UP)
	camera.make_current()
