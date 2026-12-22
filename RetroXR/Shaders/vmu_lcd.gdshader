// A VMU's LCD on the card's face. See vmu_lcd.gdshaderinc.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

#include "res://Shaders/pixel_aa.gdshaderinc"
#include "res://Shaders/vmu_lcd.gdshaderinc"

void fragment() {
	ALBEDO = vmu_lcd(UV);
}
