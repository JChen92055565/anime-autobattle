extends Node3D
## Builds the scene: environment and lighting, camera, arena, battle and HUD.
## Reacts to world changes (sky/lighting blend), ultimates (slow-mo camera) and settings.

## Optional: a finished arena from Blender (.glb). A world's own arena_model wins over this.
@export var arena_model: PackedScene

const SUN_ENERGY := 1.5
const BACK_ENERGY := 0.35
const AMBIENT_ENERGY := 0.35
const FOG_DENSITY := 0.006

var camera: Camera3D
var battle: Battle
var hud: HUD
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var back: DirectionalLight3D
var arena: Node3D
var music: AudioStreamPlayer

var _shake := 0.0
## Set from the Battle view setting (stage_view.gd).
var _cam_base := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _cam_fov := 44.0
var _focus := Vector3.ZERO
var _focus_amount := 0.0
## Ultimate camera: where it sits around _focus, how far it has swung round, and a quick zoom kick.
var _close_offset := Vector3(0.0, 1.4, 4.6)
var _orbit := 0.0
var _close_fov := 44.0
var _fov_kick := 0.0
var _cine_hero: Fighter
var _cine_id := 0
var _cine_tween: Tween
var _cine_hit := false
## Real time (ms) until which the fight is frozen for a hit-stop.
var _hitstop_until := 0
var _cinematic_busy := false
var _time := 0.0
var _world_tween: Tween


func _ready() -> void:
	process_priority = 10  # after the cutscene, so the camera jumps in the same frame
	_build_environment()
	_build_lights()
	_build_camera()
	_set_arena(arena_model)
	music = AudioStreamPlayer.new()
	music.volume_db = -8.0
	music.bus = "Music"
	add_child(music)

	battle = Battle.new()
	add_child(battle)
	battle.hit_landed.connect(_on_hit_landed)
	battle.ability_used.connect(_on_ability_used)
	battle.ultimate_started.connect(_on_ultimate)
	battle.ultimate_hit.connect(_on_ultimate_hit)
	battle.scene_started.connect(_on_scene_started)
	battle.scene_ended.connect(_on_scene_ended)
	battle.world_changed.connect(_on_world_changed)

	hud = HUD.new()
	add_child(hud)
	hud.setup(self, battle)

	Game.settings_changed.connect(_apply_settings)
	_apply_settings()
	battle.restart()
	VFX.warm_up(battle)
	_handle_dev_args()


## Dev helper: `godot --path . -- --test --shot=C:/out.png [--shot-delay=4] [--summon]`
## saves a screenshot and quits. Other flags: --fill-team, --team=id,id,.., --open-team, --wave=N,
## --set=key:value,.. (settings), --ult (fires an ultimate just before the shot; --ult-at=SECONDS shoots that long after it starts, --ult-slot=N picks the hero), --film=id,id,.. (fires these heroes' ultimates one after the other, for recording with --write-movie), --shot-on-heavy / --shot-on-taunt (shoots right after one), --panel=summon|index|settings.
func _handle_dev_args() -> void:
	var shot := ""
	var delay := 4.0
	var summon := false
	var ult := false
	var ult_at := 0.6
	var ult_slot := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		elif a.begins_with("--shot-delay="):
			delay = float(a.trim_prefix("--shot-delay="))
		elif a == "--summon":
			summon = true
		elif a == "--ult":
			ult = true
		elif a.begins_with("--ult-at="):
			# --ult-at=1.0 : seconds (real time) after the ultimate starts to take the shot.
			ult = true
			ult_at = float(a.trim_prefix("--ult-at="))
		elif a.begins_with("--ult-slot="):
			ult_slot = int(a.trim_prefix("--ult-slot=")) - 1
		elif a.begins_with("--film="):
			_film(a.trim_prefix("--film=").split(","))
		elif a.begins_with("--wave="):
			Game.wave = int(a.trim_prefix("--wave="))
			Game.best_wave = Game.wave
			battle.restart.call_deferred()
		elif a == "--open-team":
			hud.heroes_panel.open.call_deferred(0)
		elif a.begins_with("--panel="):
			hud.open_panel.call_deferred(a.trim_prefix("--panel="))
		elif a.begins_with("--team="):
			# --team=garrock,taro,sable,aira : put these fighter ids in slots 1-4.
			var ids := a.trim_prefix("--team=").split(",")
			for i in mini(ids.size(), Game.TEAM_SIZE):
				if Content.fighters.has(ids[i]):
					Game.set_slot(i, Game._add_to_roster(ids[i])["uid"])
			battle.restart.call_deferred()
		elif a.begins_with("--mode="):
			# --mode=tower|daily|rush|story : start that fight straight away.
			Modes.check_boss_day()
			var modes := {"tower": Battle.Mode.TOWER, "daily": Battle.Mode.DAILY_BOSS, "rush": Battle.Mode.BOSS_RUSH, "story": Battle.Mode.STORY}
			battle.start_mode.call_deferred(modes.get(a.trim_prefix("--mode="), Battle.Mode.WAVES))
		elif a.begins_with("--set="):
			# --set=damage_numbers:0,effects:1 : change settings (keys are in options.gd).
			for pair in a.trim_prefix("--set=").split(","):
				Game.set_setting(pair.get_slice(":", 0), float(pair.get_slice(":", 1)))
		elif a == "--fill-team":
			Game.add_gold(300)
			Game.summon(Content.banners[0], 3)
	if shot == "":
		return
	if summon:
		await get_tree().create_timer(0.5).timeout
		Game.add_gold(Content.banners[0].cost_ten)
		hud.do_summon(Content.banners[0], 10)
	var on_event := ""
	if OS.get_cmdline_user_args().has("--shot-on-heavy"):
		on_event = "last_heavy_hit"
	elif OS.get_cmdline_user_args().has("--shot-on-taunt"):
		on_event = "last_taunt"
	if on_event != "":
		# Wait for the first HEAVY hit / taunt, then shoot just after it.
		while not Engine.has_meta(on_event):
			await get_tree().process_frame
		await get_tree().create_timer(0.12).timeout
	elif ult:
		await get_tree().create_timer(maxf(0.1, delay - 0.6)).timeout
		var order: Array = battle.team.duplicate()
		if ult_slot >= 0 and battle.team_by_slot[ult_slot]:
			order.push_front(battle.team_by_slot[ult_slot])
		for f in order:
			if is_instance_valid(f) and f.alive:
				f.energy = Fighter.ENERGY_MAX
				battle.trigger_ultimate(f)
				break
		await get_tree().create_timer(ult_at, true, false, true).timeout
	else:
		await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


## Dev helper: the ultimates of these heroes, with a bit of normal fighting in between.
func _film(ids: PackedStringArray) -> void:
	for id in ids:
		await get_tree().create_timer(1.5).timeout
		for f in battle.team:
			if is_instance_valid(f) and f.data.id == id:
				f.energy = Fighter.ENERGY_MAX
				battle.trigger_ultimate(f)
		if battle.scene:
			await battle.scene_ended


## Set by the Pause button. Freezes the fight, but the menus keep working.
var paused := false
## True during the ultimate slow-mo.
var _slowmo := false
## False while the player is in another window.
var _focused := true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		if is_node_ready():
			_apply_performance()
			_apply_sound()


## Paused by the button, or by one of the pause settings.
func _should_pause() -> bool:
	return paused or (Options.on("pause_in_menus") and hud.menu_open()) or (Options.on("pause_unfocused") and not _focused)


func _process(delta: float) -> void:
	battle.scenes_visible = not hud.player_busy()
	if hud.player_busy():
		_stop_showing_ultimate()
	# Battle speed: stopped while paused, slow-mo during ultimates, else the chosen speed.
	if _should_pause():
		Engine.time_scale = 0.0
		return
	if battle.scene:
		Engine.time_scale = 1.0  # a cutscene always plays at its own speed
	elif Time.get_ticks_msec() < _hitstop_until:
		Engine.time_scale = 0.03
	elif _slowmo:
		Engine.time_scale = 0.25
	else:
		Engine.time_scale = float(Game.settings.get("speed", 1))
	_time += delta
	_move_camera()
	if battle.scene:
		_set_darkness(battle.scene.darkness)
	elif _cinematic_busy:
		_clear_shot()
	if _shake > 0.0:
		camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.25
		camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.25
		_shake = move_toward(_shake, 0.0, delta * 2.5)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


## The battle view, the close-up of an ultimate, or the camera of a cutscene.
func _move_camera() -> void:
	# Slow idle drift so the scene never looks frozen; pull in toward a fighter during ultimates.
	var drift := Vector3(sin(_time * 0.15) * 0.4, sin(_time * 0.21) * 0.1, 0)
	var close_pos := _focus + _close_offset.rotated(Vector3.UP, _orbit)
	if not Options.on("camera_sway"):
		drift = Vector3.ZERO
	camera.position = (_cam_base + drift).lerp(close_pos, _focus_amount)
	camera.look_at(_cam_target.lerp(_focus, _focus_amount), Vector3.UP)
	camera.fov = lerpf(_cam_fov, _close_fov + _fov_kick, _focus_amount)  # the close-up looks the same in every view
	if battle.scene:
		camera.look_at_from_position(battle.scene.cam_position, battle.scene.cam_target, Vector3.UP)
		camera.fov = battle.scene.cam_fov


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_F9:
				Game.reset_save()
				hud.toast("Save wiped. Fresh start.")
			KEY_P:
				hud.toggle_pause()
			KEY_F11:
				Game.set_setting("fullscreen", not Game.settings.get("fullscreen", false))
			KEY_1, KEY_2, KEY_3, KEY_4:
				battle.trigger_slot(key.keycode - KEY_1)


func shake(amount: float) -> void:
	if _should_pause():
		return  # a summon while paused must not leave a shake for later
	_shake = maxf(_shake, amount * [0.0, 0.4, 1.0][Options.num("screen_shake")])


func _on_hit_landed(big: bool, by_enemy: bool) -> void:
	if big:
		shake(0.6 if not by_enemy else 0.4)
	else:
		shake(0.08)


func _on_ability_used(f: Fighter) -> void:
	if not f.is_enemy:
		hud.show_ability(f)


# --- Ultimate cinematic -----------------------------------------------------------

func _on_ultimate(f: Fighter) -> void:
	hud.show_ultimate(f)
	Sfx.play("ult_charge")
	var style := UltFX.style_of(f.data)
	UltFX.charge(f.get_parent(), f.position, f.data.accent_color, style)
	if _cinematic_busy or not Options.on("ult_camera") or hud.player_busy():
		return
	# 1. Wind-up: hard cut to a low shot of the hero, swinging round them, world in slow motion.
	_cinematic_busy = true
	_cine_id += 1
	var id := _cine_id
	_cine_hero = f
	_cine_hit = false
	var side := 1.0 if f.position.x <= 0.0 else -1.0
	hud.cinema_bars(true)
	_focus = f.position + Vector3(0, 1.7 * f.body_scale, 0)   # chest height while they rise for the strike
	# Low, from the front: between the hero and the enemies, so we see their face.
	_close_offset = Vector3(0.0, -0.2, 4.2) * maxf(f.body_scale, 0.8)
	_close_fov = 40.0
	_fov_kick = 0.0
	_orbit = 1.15 * side
	_focus_amount = 1.0
	var swing := create_tween().set_ignore_time_scale(true)
	swing.tween_property(self, "_orbit", 0.6 * side, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_slowmo = true
	await get_tree().create_timer(0.6, true, false, true).timeout
	# 2. Burst of speed into the strike (see _on_ultimate_hit). If it never lands, wrap up anyway.
	_slowmo = false
	await get_tree().create_timer(1.4, true, false, true).timeout
	if id == _cine_id and not _cine_hit:
		_end_cinematic(id)


## 3. Impact: freeze for a split second, flash, then cut to the targets with a zoom kick.
func _on_ultimate_hit(f: Fighter, spots: Array) -> void:
	var heavy := UltFX.style_of(f.data) == UltFX.Style.HEAVY
	var support := UltFX.style_of(f.data) == UltFX.Style.SUPPORT
	if not support:
		hud.fight_flash(Color.WHITE, 0.35, 0.16)
		shake(1.4 if heavy else 1.0)
	if not _cinematic_busy or f != _cine_hero or _cine_hit or spots.is_empty():
		return
	_cine_hit = true
	var id := _cine_id
	if not support:
		_hitstop_until = Time.get_ticks_msec() + (130 if heavy else 90)
	var center := Vector3.ZERO
	for p in spots:
		center += p
	center /= spots.size()
	var side := 1.0 if f.position.x <= 0.0 else -1.0
	_focus = center + Vector3(0, 1.0, 0)
	_close_offset = Vector3(0.0, 2.2, 7.0)
	_orbit = 0.3 * side
	_fov_kick = -9.0
	var kick := create_tween().set_ignore_time_scale(true)
	kick.tween_property(self, "_fov_kick", 0.0, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	kick.parallel().tween_property(self, "_orbit", 0.12 * side, 0.7)
	await get_tree().create_timer(0.7, true, false, true).timeout
	_end_cinematic(id)


## Hides fighters standing between the camera and what it looks at, so a
## teammate never fills the close-up. Shown again when the cinematic ends.
func _clear_shot() -> void:
	var eye := camera.global_position
	var look := _cam_target.lerp(_focus, _focus_amount)
	for f in battle.team + battle.enemies:
		if not is_instance_valid(f) or f == _cine_hero:
			continue
		var p := f.position + Vector3(0, 1.0 * f.body_scale, 0)
		var seg := look - eye
		var t := clampf((p - eye).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
		var blocking := t < 0.92 and p.distance_to(eye + seg * t) < 0.9 * maxf(f.body_scale, 1.0)
		f.visible = not blocking


func _show_all_fighters() -> void:
	for f in battle.team + battle.enemies:
		if is_instance_valid(f):
			f.visible = true


## 4. Ease back to the normal battle camera.
func _end_cinematic(id: int) -> void:
	if id != _cine_id or not _cinematic_busy:
		return
	_slowmo = false
	hud.cinema_bars(false)
	_show_all_fighters()
	var back := create_tween().set_ignore_time_scale(true)
	_cine_tween = back
	back.tween_property(self, "_focus_amount", 0.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await back.finished
	if id == _cine_id:
		_cinematic_busy = false
		_cine_hero = null
		_show_all_fighters()


# --- Ultimate cutscenes -------------------------------------------------------------

func _on_scene_started(scene: UltimateScene) -> void:
	_drop_cinematic()
	hud.start_scene(scene)


func _on_scene_ended() -> void:
	_set_darkness(0.0)
	hud.end_scene()


## Ends the shorter ultimate camera at once, because a cutscene takes over.
func _drop_cinematic() -> void:
	if _cinematic_busy:
		hud.cinema_bars(false)
		_show_all_fighters()
	_cine_id += 1  # whatever is still waiting for its turn gives up
	_cinematic_busy = false
	_cine_hero = null
	_slowmo = false
	_hitstop_until = 0
	_focus_amount = 0.0
	if _cine_tween:
		_cine_tween.kill()


## The player opened a menu or a summon: an ultimate that is still being shown makes way.
## The ultimate itself goes on (a cutscene deals the rest of its damage at once).
func _stop_showing_ultimate() -> void:
	if battle.scene == null and not _cinematic_busy:
		return
	if battle.scene:
		battle.scene.skip()
	_drop_cinematic()
	hud.stop_ultimate()
	_move_camera()  # also when the fight is paused from here on


## 0 = the light of the world, 1 = as dark as a cutscene gets.
func _set_darkness(amount: float) -> void:
	var share := lerpf(1.0, UltimateScene.DARKEST, amount)
	sun.light_energy = SUN_ENERGY * share
	back.light_energy = BACK_ENERGY * share
	env.ambient_light_energy = AMBIENT_ENERGY * lerpf(1.0, 0.45, amount)
	env.background_energy_multiplier = share
	env.fog_light_energy = share
	env.volumetric_fog_density = FOG_DENSITY * share


# --- Worlds -----------------------------------------------------------------------

func _on_world_changed(world: WorldData) -> void:
	if world == null:
		return
	var first := _world_tween == null
	if _world_tween:
		_world_tween.kill()
	var d := 0.01 if first else 2.5
	_world_tween = create_tween().set_parallel(true)
	_world_tween.tween_property(sky_mat, "sky_top_color", world.sky_top, d)
	_world_tween.tween_property(sky_mat, "sky_horizon_color", world.sky_horizon, d)
	_world_tween.tween_property(sky_mat, "ground_horizon_color", world.sky_horizon.darkened(0.5), d)
	_world_tween.tween_property(env, "ambient_light_color", world.ambient, d)
	_world_tween.tween_property(env, "fog_light_color", world.fog, d)
	_world_tween.tween_property(env, "volumetric_fog_albedo", world.fog.lightened(0.4), d)
	_world_tween.tween_property(sun, "light_color", world.sun, d)
	if world.arena_model:
		_set_arena(world.arena_model)
	elif arena is Arena:
		(arena as Arena).set_colors(world.rune, world.floor_color, d)
	elif arena_model == null:
		_set_arena(null)
		(arena as Arena).set_colors(world.rune, world.floor_color, 0.01)
	if world.music and music.stream != world.music:
		music.stream = world.music
		music.play()
	if not first:
		hud.banner(world.display_name.to_upper(), world.rune.lightened(0.3), 2.0)
		hud.fight_flash(world.sky_horizon, 0.5, 0.8)


func _set_arena(scene: PackedScene) -> void:
	if arena:
		arena.queue_free()
	arena = scene.instantiate() if scene else Arena.new()
	if scene:
		ModelKit.toonify(arena, true, 0.012)
	add_child(arena)


# --- Settings ---------------------------------------------------------------------

func _apply_settings() -> void:
	_apply_view()
	_apply_graphics()
	_apply_performance()
	_apply_sound()


## The camera part of the Battle view.
func _apply_view() -> void:
	var view := StageView.current()
	_cam_base = view["camera"]
	_cam_target = view["look_at"]
	_cam_fov = view["fov"]
	camera.fov = _cam_fov
	camera.look_at_from_position(_cam_base, _cam_target)


## quality: 0 Low, 1 Medium, 2 High, 3 Ultra
func _apply_graphics() -> void:
	var q := Options.num("quality")
	env.glow_enabled = q >= 1 and Options.on("bloom")
	env.ssao_enabled = q >= 2
	env.ssil_enabled = q >= 3
	env.volumetric_fog_enabled = q >= 2 and Options.on("fog")
	sun.shadow_enabled = q >= 1 and Options.on("shadows")
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][q]
	var sharpness: float = [0.5, 0.75, 1.0][Options.num("render_scale")]
	vp.scaling_3d_scale = minf(sharpness, 0.75) if q == 0 else sharpness


## Window mode, VSync and frame rate.
func _apply_performance() -> void:
	var limit: int = [30, 60, 120, 0][Options.num("fps_limit")]  # 0 = no limit
	if Options.on("save_power") and not _focused:
		limit = 30
	Engine.max_fps = limit
	if DisplayServer.get_name() == "headless":
		return
	var vsync := DisplayServer.VSYNC_ENABLED if Options.on("vsync") else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != vsync:
		DisplayServer.window_set_vsync_mode(vsync)
	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if Options.on("fullscreen") != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Options.on("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)


func _apply_sound() -> void:
	_set_volume("Master", Options.amount("volume"))
	_set_volume("Sfx", Options.amount("sfx_volume"))
	_set_volume("Music", Options.amount("music_volume"))
	AudioServer.set_bus_mute(0, Options.on("mute_unfocused") and not _focused)


func _set_volume(bus_name: String, volume: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus_name), linear_to_db(maxf(volume, 0.0001)))


# --- Scene setup ------------------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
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
	env.ambient_light_energy = AMBIENT_ENERGY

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
	env.volumetric_fog_density = FOG_DENSITY
	env.volumetric_fog_albedo = Color(0.9, 0.8, 1.0)
	env.volumetric_fog_emission = Color(0.05, 0.03, 0.1)

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.12

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_lights() -> void:
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.72)
	sun.light_energy = SUN_ENERGY
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.light_volumetric_fog_energy = 1.5
	add_child(sun)
	# The toon shader puts the heroes' rim light on the sun's side.
	RenderingServer.global_shader_parameter_set("sun_direction", -sun.transform.basis.z)

	# Cool back light for anime-style rim highlights.
	back = DirectionalLight3D.new()
	back.light_color = Color(0.55, 0.7, 1.0)
	back.light_energy = BACK_ENERGY
	back.rotation_degrees = Vector3(-25, 150, 0)
	add_child(back)


func _build_camera() -> void:
	camera = Camera3D.new()
	add_child(camera)
	_apply_view()
	camera.make_current()
