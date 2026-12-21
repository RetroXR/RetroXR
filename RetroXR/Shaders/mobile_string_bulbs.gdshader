shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float energy = 0.0;

void fragment() {
	// COLOR carries the MultiMesh instance tint for a multicolour strand.
	ALBEDO = tint.rgb * COLOR.rgb * (0.22 + energy);
}
