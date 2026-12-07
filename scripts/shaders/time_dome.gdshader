shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 둥근 막 (시간 감속 구역, 철벽 껍데기): 안에서 봐도 보인다. 가장자리가 밝고, 가는 고리 줄이 천천히 흐르며,
// hex 가 1 이면 육각 무늬가 비친다 (철벽). fade 1 → 0 으로 사라진다.

uniform vec4 tint : source_color = vec4(0.45, 0.7, 1.0, 1.0);
uniform float fade = 1.0;
uniform float flow = -0.25;
uniform float hex = 0.0;
uniform float flash = 0.0;
uniform float density = 6.0;
uniform float base = 0.08;      // 정면으로 봐도 남는 옅은 막   // 고리 줄 촘촘함 (1m 에 몇 줄)

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float fr = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	fr = fr * fr;
	float y = lpos.y;
	float s = fract(y * density - TIME * flow);
	float lines = smoothstep(0.82, 0.97, s) * 0.55;
	float h = 0.0;
	if (hex > 0.0) {
		vec2 p = vec2(atan(lpos.z, lpos.x) * 3.0, y * 5.0);
		vec2 a = mod(p, vec2(1.0, 1.732)) - vec2(0.5, 0.866);
		vec2 b = mod(p + vec2(0.5, 0.866), vec2(1.0, 1.732)) - vec2(0.5, 0.866);
		vec2 g = dot(a, a) < dot(b, b) ? a : b;
		vec2 q = abs(g);
		h = smoothstep(0.40, 0.47, max(q.x * 0.866 + q.y * 0.5, q.y)) * hex;
	}
	float a = (base + 0.9 * fr + lines * (1.0 - hex) + h * 0.55 + flash * 0.5) * fade;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(fr * 0.5 + flash * 0.6, 0.0, 1.0));
	ALPHA = clamp(a, 0.0, 0.9);
}
