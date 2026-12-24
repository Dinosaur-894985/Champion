shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
// 거상의 공격이 떨어질 바닥 자리. 테두리가 먼저 보이고, 안쪽이 다 차오르면 맞는다 (BossMark).
//   shape 0 원, 1 부채꼴 (앞 = +Z), 2 앞으로 뻗은 띠
uniform vec4 tint : source_color = vec4(1.0, 0.30, 0.10, 1.0);
uniform int shape = 0;
uniform vec2 size = vec2(3.0, 3.0);     // 판 반 크기 (m)
uniform float half_angle = 1.0;         // 부채꼴 반각
uniform float inner = 0.0;              // 안쪽 빈 반지름 (m)
uniform float fill = 0.0;               // 0 → 1
uniform float amount = 1.0;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * size;   // x 옆, y 앞(+Z)
	float edge;     // 안쪽이 +, 가장자리에서 0 (m)
	float k;        // 차오르는 방향 0~1
	if (shape == 2) {
		edge = min(size.x - abs(p.x), min(p.y + size.y, size.y - p.y));
		k = (p.y + size.y) / (2.0 * size.y);
	} else {
		float r = length(p);
		edge = min(size.x - r, r - inner + (inner > 0.0 ? 0.0 : 100.0));
		k = (r - inner) / max(size.x - inner, 0.01);
		if (shape == 1) {
			float a = abs(atan(p.x, p.y));
			edge = min(edge, (half_angle - a) * r);
		}
	}
	if (edge < 0.0) {
		discard;
	}
	float aa = max(fwidth(edge), 0.01);
	float line = 1.0 - smoothstep(0.13, 0.13 + aa, edge);
	float ink = 1.0 - smoothstep(0.24, 0.24 + aa, edge);
	float full = step(k, fill);
	float front = smoothstep(fill - 0.12, fill, k) * full;
	float hatch = step(0.5, fract((p.x + p.y) * 0.55 - TIME * 0.7));
	float a = 0.13 + 0.07 * hatch + full * 0.24 + front * 0.22;
	vec3 col = tint.rgb;
	col = mix(col, vec3(0.12, 0.02, 0.03), ink * (1.0 - line));
	col = mix(col, vec3(1.0, 0.86, 0.55), line * (0.35 + 0.4 * fill));
	a = max(a, max(line * 0.95, ink * 0.6));
	ALBEDO = col;
	ALPHA = a * amount;
}
