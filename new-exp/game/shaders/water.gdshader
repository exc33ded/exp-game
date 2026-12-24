shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.03 * sin(world.x * 1.3 + TIME * 1.4) + 0.03 * sin(world.z * 1.7 - TIME * 1.1);
}
void fragment() {
	vec2 a = texture(noise_tex, world.xz * 0.07 + TIME * 0.012).rg;
	float b = texture(noise_tex, world.xz * 0.13 - TIME * 0.017).r;
	float edge = 1.0 - smoothstep(0.03, 0.12, abs(a.r - b));
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = mix(vec3(0.03, 0.30, 0.31), vec3(0.42, 0.82, 0.74), fres * 0.7) + edge * 0.16;
	ALPHA = clamp(0.34 + fres * 0.5 + edge * 0.15, 0.0, 0.95);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
