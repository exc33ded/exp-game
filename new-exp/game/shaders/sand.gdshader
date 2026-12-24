shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 dark : source_color = vec3(0.655, 0.545, 0.37);
uniform vec3 light : source_color = vec3(0.83, 0.74, 0.54);
uniform float water = -0.35;
varying vec3 world;
varying float up;
varying float trodden;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up = NORMAL.y; trodden = COLOR.r; }
void fragment() {
	float big = texture(noise_tex, world.xz * 0.021).r;
	float mid = texture(noise_tex, world.xz * 0.11 + 0.3).r;
	float fine = texture(noise_tex, world.xz * 0.7).r;
	float ripple = sin((world.x * 0.5 + world.z) * 7.0 + (mid - 0.5) * 16.0) * 0.5 + 0.5;
	vec3 c = mix(dark, light, clamp(big * 0.6 + mid * 0.45 + ripple * 0.10 + (fine - 0.5) * 0.5, 0.0, 1.0));
	// weed and algae over sand nobody walks on
	float weed = smoothstep(0.40, 0.60, mid * 0.55 + big * 0.45 + (fine - 0.5) * 0.30 + (0.5 - trodden) * 0.55);
	c = mix(c, mix(vec3(0.10, 0.20, 0.10), vec3(0.30, 0.37, 0.15), clamp(fine * 0.8 + big * 0.5 - 0.15, 0.0, 1.0)), weed * 0.80);
	c *= 1.0 + 0.10 * smoothstep(0.7, 1.0, trodden);
	// steep places are old reef: layers of coral rock with sand lying on the edges
	float steep = 1.0 - smoothstep(0.50, 0.74, up + (mid - 0.5) * 0.35);
	float y = world.y * 0.62 + (big - 0.5) * 3.0 + (mid - 0.5) * 0.9;
	float layer = fract(y);
	float which = fract(sin(floor(y) * 12.9898) * 43758.5);
	vec3 reef = mix(vec3(0.085, 0.20, 0.19), vec3(0.30, 0.17, 0.155), smoothstep(0.25, 0.75, which));
	reef = mix(reef, vec3(0.36, 0.33, 0.21), 0.5 * step(0.8, which));
	reef *= mix(0.55, 1.25, smoothstep(0.0, 0.25, layer)) * (0.65 + 0.7 * fine);
	float hole = smoothstep(0.60, 0.68, texture(noise_tex, vec2(world.x + world.z, world.y * 1.6) * 0.23).r);
	reef *= 1.0 - 0.45 * hole;
	c = mix(c, reef, steep);
	float wet = 1.0 - smoothstep(water, water + 0.45, world.y);
	c = mix(c, c * vec3(0.42, 0.52, 0.52), wet * 0.8);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.45, wet);
}
