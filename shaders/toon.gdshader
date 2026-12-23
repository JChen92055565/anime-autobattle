// Anime-style cel shader: light and shadow with a soft edge that has a warm glow,
// tinted shadows, a crisp specular dot and a rim light. Pair with outline.gdshader as next_pass.
// The look itself is in toon_body.gdshaderinc.
shader_type spatial;
render_mode cull_back;

#include "toon_body.gdshaderinc"
