// A VMU's LCD drawn flat, for the fullscreen picture. See vmu_lcd.gdshaderinc.
shader_type canvas_item;

#include "res://Shaders/pixel_aa.gdshaderinc"
#include "res://Shaders/vmu_lcd.gdshaderinc"

void fragment() {
	COLOR = vec4(vmu_lcd(UV), 1.0);
}
