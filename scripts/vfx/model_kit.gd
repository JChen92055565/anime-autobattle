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
	if mat_name.ends_with("_keep") or not (src is BaseMaterial3D):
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
