// The toon shader for thin parts with soft edges that lie on the face
// (iris, eyebrows and eyelashes of VRoid heroes).
shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;

#define BLEND
#include "toon_body.gdshaderinc"
