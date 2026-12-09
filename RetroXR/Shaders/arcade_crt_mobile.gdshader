// The cabinet monitor with the TV's CRT tube: the mobile tier (crt_mobile, unshaded,
// the glass corner scissored so the draw stays opaque), as crt_effect_mobile.gdshader.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

#include "res://Shaders/crt_mobile.gdshaderinc"
#include "res://Shaders/pixel_aa.gdshaderinc"

#define CRT_FAST
#include "res://Shaders/arcade_crt_surface.gdshaderinc"
