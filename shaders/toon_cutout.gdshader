// The toon shader for textures with holes in them (clothes and hair of VRoid heroes).
// Shows both sides, because sleeves and skirts are a single thin layer.
shader_type spatial;
render_mode cull_disabled, fog_disabled;

#define CUTOUT
#include "toon_body.gdshaderinc"
