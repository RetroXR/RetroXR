// segment_lcd.gdshaderinc's LCD, glowing (the machine's Self-Lit Screen switched on).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://Shaders/segment_lcd.gdshaderinc"

void fragment() {
	ALBEDO = segment_lcd(UV);
}
