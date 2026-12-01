// What the projected city layers share: where a direction falls in the panorama, and the storm drawn over it.
//
// The panorama's columns run from az_max at the left to az_min at the right (azimuth 0 straight out through the
// glass, positive toward +X), its rows from el_max at the top. `to_local` takes world space into the room's own.
uniform sampler2D flake_tex : filter_linear_mipmap, repeat_enable;      // R big flakes, G a finer sheet, B squalls
uniform mat4 to_local;
uniform vec3 proj_p;
uniform vec4 range_rad;     // az_min, az_max, el_min, el_max
uniform float light_range = 4.0;
uniform float exposure = 1.0;
uniform vec3 fog_color = vec3(0.05, 0.055, 0.08);
uniform float squall = 0.0006;      // a squall's extra extinction a meter, where it is thickest
uniform float snow = 0.5;           // how bright the far snowfall is
uniform vec2 wind_uv = vec2(0.035, 0.085);      // the far snow's drift, panorama uv a second: south, and down

vec2 pano_uv(vec3 d) {
	float az = atan(d.x, d.z);
	float el = asin(clamp(d.y, -1.0, 1.0));
	return vec2((range_rad.y - az) / (range_rad.y - range_rad.x), (range_rad.w - el) / (range_rad.w - range_rad.z));
}

vec3 storm(vec3 col, vec2 uv, float dist) {
	// squalls cross the view: the storm thickens and thins, nearer things less than far ones
	float g = texture(flake_tex, uv * vec2(1.3, 0.9) + vec2(-TIME * 0.011, TIME * 0.003)).b;
	float f = 1.0 - exp(-dist * squall * smoothstep(0.35, 0.75, g));
	col = mix(col, fog_color, f);
	// the snow falling far off: two sheets drifting with the wind in the panorama's own frame
	float s1 = texture(flake_tex, uv * vec2(22.0, 13.0) - wind_uv * TIME).r;
	float s2 = texture(flake_tex, uv * vec2(41.0, 25.0) - wind_uv * TIME * 0.62 + vec2(0.37, 0.11)).g;
	col += (fog_color * 2.2 + col * 0.35) * (s1 * 0.7 + s2 * 0.5) * snow;
	return col;
}
