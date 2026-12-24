shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	float h = UV.y;
	float s = texture(noise_tex, vec2(UV.x * 9.0, h * 0.35 + TIME * 0.008)).r;
	float f = texture(noise_tex, vec2(UV.x * 34.0, h * 0.8 - TIME * 0.02)).r;
	float k = clamp(h * 1.25 + (s - 0.5) * 0.75 + (f - 0.5) * 0.18, 0.0, 1.0);
	vec3 c = mix(vec3(0.004, 0.055, 0.075), vec3(0.015, 0.30, 0.31), smoothstep(0.05, 0.45, k));
	c = mix(c, vec3(0.38, 0.80, 0.70), smoothstep(0.42, 0.85, k));
	c = mix(c, vec3(0.80, 0.95, 0.88), smoothstep(0.85, 1.0, k));
	ALBEDO = mix(vec3(0.16, 0.48, 0.44), c, smoothstep(-0.02, 0.22, h));
	ALPHA = COLOR.a;
}
