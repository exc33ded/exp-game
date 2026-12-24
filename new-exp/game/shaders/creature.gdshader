shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool painted = false;
uniform float rough = 0.6;
uniform float flash = 0.0;
uniform bool wings = false;
uniform float fold = 0.0;

void vertex() {
	if (wings) {
		float a = abs(VERTEX.x);
		float flap = sin(TIME * 5.0 - a * 1.6) * 0.34 * (1.0 - fold);
		VERTEX.y += flap * a * a + fold * a * 0.55;
		VERTEX.x *= 1.0 - 0.55 * fold;
		VERTEX.x += (VERTEX.z < -0.5 ? sin(TIME * 4.0 + VERTEX.z * 3.0) * 0.12 * (-VERTEX.z - 0.5) : 0.0);
	}
}

void fragment() {
	vec3 c = painted ? COLOR.rgb : tint.rgb;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = rough;
	EMISSION = c * rim * 0.25 + vec3(1.0, 0.85, 0.65) * flash * 0.8;
}
