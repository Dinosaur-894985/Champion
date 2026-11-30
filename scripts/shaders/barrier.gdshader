shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
// 반사 방벽: 육각 무늬 + 가장자리가 밝은 얇은 막. 생길 때 / 막을 때 번쩍 (flash)

uniform vec4 tint : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float strength = 1.0;
uniform float flash = 0.0;

float hex_edge(vec2 p) {
	p *= vec2(1.0, 1.1547);
	vec2 a = mod(p, vec2(1.0, 1.732)) - vec2(0.5, 0.866);
	vec2 b = mod(p + vec2(0.5, 0.866), vec2(1.0, 1.732)) - vec2(0.5, 0.866);
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	float d = max(q.x * 0.866 + q.y * 0.5, q.y);
	return smoothstep(0.40, 0.47, d);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float rim = smoothstep(0.55, 1.0, r);
	float hex = hex_edge(UV * 7.0 + vec2(0.0, TIME * 0.4));
	float wave = 0.5 + 0.5 * sin(r * 14.0 - TIME * 9.0);
	float a = (0.10 + hex * 0.32 + rim * 0.55 + wave * 0.06 + flash * 0.6) * strength;
	a *= smoothstep(1.0, 0.94, r);
	ALBEDO = tint.rgb * (1.0 + flash);
	ALPHA = clamp(a, 0.0, 1.0);
}
