shader_type spatial;
render_mode cull_disabled;
uniform float sway = 1.0;
global uniform float in_the_way;   // what is nearer to the camera than this, and before Kit, thins out (scripts/camera.gd)
uniform vec3 bend = vec3(0.0);   // towards an answering bell
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = VERTEX.y;
	VERTEX.x += sway * sin(TIME * 0.7 + o.x + h * 0.25) * h * h * 0.0035;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * bend * sway * h * h * 0.012;
	VERTEX.z += sway * cos(TIME * 0.55 + o.z + h * 0.2) * h * h * 0.0025;
}
void fragment() {
	float near = (1.0 - smoothstep(in_the_way - 0.5, in_the_way, -VERTEX.z)) * (1.0 - smoothstep(0.6, 1.0, length(VERTEX.xy)));
	if (!IN_SHADOW_PASS && near * 0.9 > fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) ) discard;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
	EMISSION = COLOR.rgb * 0.06;
}
