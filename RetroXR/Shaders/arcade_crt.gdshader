// The cabinet monitor with the TV's CRT tube (crt_filter): the full tier. Body in
// arcade_crt_surface.gdshaderinc; ArcadeScreenModule.crt_shader() picks this or the
// mobile tier as RetroTV.crt_shader() does. The scope's lens keeps
// arcade_screen.gdshader: it is an eyepiece, not a tube.
shader_type spatial;
// cull_back and blended at the rounded glass edge, as crt_effect.gdshader.
render_mode cull_back, shadows_disabled, fog_disabled;

#include "res://Shaders/crt_filter.gdshaderinc"
#include "res://Shaders/pixel_aa.gdshaderinc"

// filter_linear is REQUIRED by pixel_aa (it does the sub-pixel ramp).
#include "res://Shaders/arcade_crt_surface.gdshaderinc"
