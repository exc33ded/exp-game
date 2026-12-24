shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 dark : source_color = vec3(0.24, 0.165, 0.12);
uniform vec3 light : source_color = vec3(0.52, 0.37, 0.25);
varying vec3 p;
varying vec3 n;
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
	vec3 a = abs(n);
	vec2 uv = a.y > 0.6 ? p.xz : (a.x > 0.6 ? p.zy : p.xy);  // boards run along the first axis
	float row = floor(uv.y / 0.32);
	float edge = abs(fract(uv.y / 0.32) - 0.5) * 2.0;
	float grain = texture(noise_tex, vec2(uv.x * 0.09 + row * 0.37, uv.y * 0.9)).r;
	float tone = fract(sin(row * 12.99) * 437.5);
	vec3 c = mix(dark, light, clamp(grain * 0.9 + tone * 0.35 - 0.12, 0.0, 1.0));
	c *= 1.0 - 0.62 * smoothstep(0.88, 0.98, edge);
	ALBEDO = mix(c, vec3(0.30, 0.40, 0.24), smoothstep(0.55, 0.75, texture(noise_tex, uv * 0.13).r) * 0.45 * step(0.6, a.y));
	ROUGHNESS = 0.78;
}
