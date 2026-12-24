shader_type spatial;
// Big rocks: the model's own colours, broken up by layers and holes like the reef in sand.gdshader.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 n;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec2 side = abs(n.x) > abs(n.z) ? world.zy : world.xy;
	vec2 uv = mix(side, world.xz, step(0.65, abs(n.y)));
	float mid = texture(noise_tex, uv * 0.09).r;
	float fine = texture(noise_tex, uv * vec2(0.28, 0.75)).r;
	float layer = fract(world.y * 0.55 + (mid - 0.5) * 3.0);
	float hole = smoothstep(0.60, 0.68, texture(noise_tex, uv * vec2(0.21, 0.37) + 0.4).r);
	vec3 c = COLOR.rgb * mix(0.62, 1.18, smoothstep(0.0, 0.22, layer)) * (0.55 + 0.9 * fine) * (1.0 - 0.4 * hole);
	ALBEDO = mix(c, vec3(0.20, 0.30, 0.13) * (0.6 + 0.8 * fine), smoothstep(0.55, 0.85, n.y + (mid - 0.5) * 0.6) * 0.7);
	ROUGHNESS = 0.95;
}
