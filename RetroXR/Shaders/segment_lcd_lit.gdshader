// segment_lcd.gdshaderinc's LCD, lit by the room, as a panel with no light of its own is.
shader_type spatial;
render_mode cull_disabled, fog_disabled;

#include "res://Shaders/segment_lcd.gdshaderinc"

void fragment() {
	ALBEDO = segment_lcd(UV);
	// As the glass round it (the panel's own look).
	ROUGHNESS = gloss;
	SPECULAR = 0.5;
}
