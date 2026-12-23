class_name ModelKit
extends RefCounted
## Helpers for models exported from Blender (.glb):
## - toonify(): swaps their materials for the game's anime cel shader + outline,
##   keeping each material's colour, texture and emission.
## - find_anim(): finds an animation by a loose name ("attack" matches
##   "Attack", "Armature|attack_01", "Sword_Attack"...).
##
## Material name tricks (set the name in Blender):
##   ends with "_keep"  -> left exactly as exported (glass, special effects)
##   contains "glow"    -> becomes a bright glowing material (blooms)
##   contains "nooutline" -> cel shaded but no outline
##
## Models from VRoid Studio (.vrm) come with their own "MToon" materials.
## Those are swapped for the same cel shading, so they match everything else.

const CUTOUT_SHADER := preload("res://shaders/toon_cutout.gdshader")
const BLEND_SHADER := preload("res://shaders/toon_blend.gdshader")
const OUTLINE_CUTOUT_SHADER := preload("res://shaders/outline_cutout.gdshader")
## The anime look of VRoid heroes (Genshin-style): a hard edge between light and shadow,
## shadows that are a deeper, richer version of the colour (not grey), a thin rim of light
## on the sun's side, and coloured outlines a fixed number of pixels wide.
## Shadow colour on the skin: warm and light, so faces and arms never look dirty.
const SKIN_SHADOW := Color(0.96, 0.74, 0.72)
## Shadow colour on clothes and hair: a cool, saturated tint.
const CLOTH_SHADOW := Color(0.76, 0.7, 0.9)
## Softness of the light/shadow edge. Small = crisp two-tone anime shading.
const VROID_BAND := 0.025
## Outline width of VRoid heroes, in pixels at 1080p.
const VROID_LINE := 1.5
## Brightness of materials with "glow" in their name.
const VROID_GLOW := 2.6


## Replaces the materials on every mesh under `root`. Returns the meshes
## (so the caller can drive the hit-flash on them).
static func toonify(root: Node, outline := true, outline_thickness := 0.011) -> Array[GeometryInstance3D]:
	var meshes: Array[GeometryInstance3D] = []
	var cache := {}
	for node in _all_nodes(root):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		meshes.append(mi)
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null:
				mi.set_surface_override_material(i, VFX.toon(Color(0.85, 0.85, 0.85), 0.0, outline, outline_thickness))
				continue
			if not cache.has(src):
				cache[src] = _convert(src, outline, outline_thickness)
			mi.set_surface_override_material(i, cache[src])
	return meshes


static func _convert(src: Material, outline: bool, thickness: float) -> Material:
	var mat_name := src.resource_name.to_lower()
	if mat_name.ends_with("_keep"):
		return src
	if _is_mtoon(src):
		return _convert_mtoon(src, outline)
	if not (src is BaseMaterial3D):
		return src
	var base := src as BaseMaterial3D
	if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return src  # see-through materials keep their look
	var color := base.albedo_color
	if mat_name.contains("glow"):
		return VFX.glow(color if color != Color.WHITE else base.emission, 4.0)
	var emission := 0.0
	if base.emission_enabled:
		emission = base.emission_energy_multiplier
	var toon := VFX.toon(color, emission, outline and not mat_name.contains("nooutline"), thickness)
	if base.albedo_texture:
		toon.set_shader_parameter("albedo_texture", base.albedo_texture)
		if toon.next_pass:  # the colour is in the texture, so use a brown that suits skin and cloth
			(toon.next_pass as ShaderMaterial).set_shader_parameter("outline_color", Color(0.24, 0.13, 0.14))
	return toon


## True for the materials that the VRM addon gives VRoid models.
static func _is_mtoon(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.get_file().begins_with("mtoon")


## VRoid material -> the game's cel shading, with the same colour and texture.
static func _convert_mtoon(src: ShaderMaterial, outline: bool) -> ShaderMaterial:
	var picture: Texture2D = src.get_shader_parameter("_MainTex")
	var color: Color = src.get_shader_parameter("_Color")
	var see_through := src.shader.resource_path.get_file().begins_with("mtoon_trans")
	var part := src.resource_name.to_upper()
	var face := part.contains("_FACE") or part.contains("_EYE")
	var m := ShaderMaterial.new()
	m.resource_name = src.resource_name
	m.shader = BLEND_SHADER if see_through else CUTOUT_SHADER
	m.render_priority = src.render_priority  # keeps the iris under the lashes
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("albedo_texture", picture)
	# VRoid paints shine into its textures, so the shader adds none.
	m.set_shader_parameter("specular_strength", 0.0)
	m.set_shader_parameter("band_smooth", VROID_BAND)
	m.set_shader_parameter("band_offset", -0.2)
	m.set_shader_parameter("edge_warmth", 0.12)
	m.set_shader_parameter("cast_shadow_strength", 0.45)
	# A little light of their own, so dark boots and trousers stay readable (heroes skip the fog
	# that used to brighten them, because it also washed their colours out).
	m.set_shader_parameter("emission_strength", 0.0 if face else 0.16)
	m.set_shader_parameter("rim_strength", 0.0 if face or see_through else 0.55)
	m.set_shader_parameter("rim_width", 0.2)
	m.set_shader_parameter("rim_from_base", 1.0)
	m.set_shader_parameter("rim_lit_side", 1.0)
	if face:  # always evenly lit, like in anime: shadows on a nose or cheek look like dirt
		m.set_shader_parameter("shadow_color", Color.WHITE)
		m.set_shader_parameter("edge_warmth", 0.0)
	elif part.contains("SKIN"):
		m.set_shader_parameter("shadow_color", SKIN_SHADOW)
	else:
		m.set_shader_parameter("shadow_color", CLOTH_SHADOW)
	if part.contains("GLOW"):  # lights and magic on the outfit: evenly lit, and bright enough to bloom
		m.set_shader_parameter("shadow_color", Color.WHITE)
		m.set_shader_parameter("rim_strength", 0.0)
		m.set_shader_parameter("emission_strength", VROID_GLOW)
		return m
	var line := src.next_pass as ShaderMaterial
	if outline and line:  # VRoid only gives an outline to the parts that need one
		var o := ShaderMaterial.new()
		o.shader = OUTLINE_CUTOUT_SHADER
		o.set_shader_parameter("thickness", VROID_LINE)
		o.set_shader_parameter("tint_from_texture", 0.85)
		o.set_shader_parameter("outline_color", Color(0.35, 0.25, 0.3))
		o.set_shader_parameter("albedo_texture", picture)
		o.set_shader_parameter("width_texture", line.get_shader_parameter("_OutlineWidthTexture"))
		m.next_pass = o
	return m


static func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = [root]
	var i := 0
	while i < out.size():
		out.append_array(out[i].get_children())
		i += 1
	return out


static func find_anim_player(root: Node) -> AnimationPlayer:
	for node in _all_nodes(root):
		if node is AnimationPlayer:
			return node
	return null


## First animation whose name matches one of `keys` (case-insensitive):
## an exact name wins, then a name that ends with the key, then one that contains it.
static func find_anim(player: AnimationPlayer, keys: Array) -> String:
	if player == null:
		return ""
	var names := player.get_animation_list()
	for key in keys:
		var k := str(key).to_lower()
		for n in names:
			var low := str(n).to_lower()
			if low == k or low.ends_with("|" + k) or low.ends_with("/" + k):
				return n
		for n in names:
			if str(n).to_lower().ends_with(k):
				return n
		for n in names:
			if str(n).to_lower().contains(k):
				return n
	return ""
