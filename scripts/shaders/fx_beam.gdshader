shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// a 에서 b 로 가는 빛줄기. 늘 카메라를 바라보는 띠.  UV = (옆 0~1, 앞으로 0~1)
//   bolt 0 : 하얀 심 + 둘레를 감는 빛 가닥    bolt 1 : 꺾이는 번개 + 곁가지
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.5, 0.7, 1.0, 1.0);
uniform vec3 a = vec3(0.0);
uniform vec3 b = vec3(0.0, 0.0, -1.0);
uniform float width = 0.3;
uniform float fade = 1.0;     // 1 → 0
uniform float head = 1.0;     // 어디까지 뻗었나 0~1
uniform float tail = 0.0;     // 어디부터 남아 있나 0~1 (지나간 자취가 뒤에서부터 지워진다)
uniform float bolt = 0.0;
uniform float seed = 0.0;

varying float len;
varying float near;

void vertex() {
	vec3 va = (VIEW_MATRIX * vec4(a, 1.0)).xyz;
	vec3 vb = (VIEW_MATRIX * vec4(b, 1.0)).xyz;
	vec3 p = mix(va, vb, UV.y);
	vec3 ax = normalize(vb - va + vec3(0.00001));
	vec3 side = cross(ax, normalize(p + vec3(0.0, 0.0, -0.00001)));
	side = length(side) > 0.001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	VERTEX = p + side * (UV.x * 2.0 - 1.0) * width * (bolt > 0.5 ? 1.0 : 0.55 + 0.45 * fade);
	len = distance(a, b);
	near = -p.z;
}

float jag(float y, float s) {
	return (fx_noise(vec2(y * 1.1, s)) - 0.5) * 0.9 + (fx_noise(vec2(y * 3.7, s + 5.0)) - 0.5) * 0.5 + (fx_noise(vec2(y * 11.0, s + 9.0)) - 0.5) * 0.16;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = UV.y * len;
	float ends = smoothstep(0.0, 0.35, y) * (1.0 - smoothstep(len - 0.35, len, y));
	float on = step(UV.y, head) * smoothstep(tail - 0.02, tail + 0.12, UV.y);
	float col_h;
	float al;
	if (bolt > 0.5) {
		float s = seed + floor(TIME * 26.0) * 7.3;
		float r = 1.6 / max(width, 0.1);
		float c = jag(y * r, s) * 0.75 * mix(0.25, 1.0, ends);
		float d = abs(x - c);
		float w = 0.07 * (0.4 + 0.6 * fade);
		float main_l = 1.0 - smoothstep(w * 0.4, w, d);
		float c2 = c + jag(y * r + 40.0, s + 3.0) * 0.9;
		float gate = smoothstep(0.52, 0.62, fx_noise(vec2(y * r * 0.45, s + 21.0)));
		float twig = (1.0 - smoothstep(0.01, 0.045, abs(x - c2))) * gate;
		float halo = exp(-d * 5.5) * (1.0 - smoothstep(0.7, 1.0, abs(x)));
		al = clamp(main_l + twig * 0.7 + halo * 0.5, 0.0, 1.0);
		col_h = clamp(main_l * 1.05 + twig * 0.72 + halo * 0.42, 0.0, 1.05);
	} else {
		float d = abs(x);
		float core = 1.0 - smoothstep(0.03, 0.17, d);
		float turn = y * 3.2 - TIME * 16.0 + seed;
		float s1 = exp(-pow((x - sin(turn) * 0.62) * 9.0, 2.0)) * (0.55 + 0.45 * cos(turn));
		float s2 = exp(-pow((x - sin(turn + PI) * 0.62) * 9.0, 2.0)) * (0.55 + 0.45 * cos(turn + PI));
		float n = fx_noise(vec2(x * 3.0 + seed, y * 1.4 - TIME * 14.0));
		float halo = pow(max(1.0 - d, 0.0), 2.2) * (0.35 + 0.65 * n);
		// 사라질 때는 가장자리부터 결이 찢어진다
		float keep = smoothstep(1.0 - fade - 0.15, 1.0 - fade + 0.15, n * 0.6 + core * 0.35 + 0.05);
		al = clamp(core + (s1 + s2) * 0.75 + halo * 1.1, 0.0, 1.0) * keep;
		col_h = clamp(core * 1.05 + (s1 + s2) * 0.6 + halo * 0.62 - (1.0 - fade) * 0.45, 0.0, 1.05);
	}
	al *= smoothstep(0.5, 2.6, near);   // 1인칭: 눈앞을 하얗게 덮지 않게
	al *= on * smoothstep(0.0, 0.25, fade) * mix(0.35, 1.0, ends);
	ALBEDO = fx_heat(col_h, tint.rgb) * (0.7 + 1.9 * col_h * col_h) * al;
	ALPHA = al * mix(0.95, 0.65, col_h);
}
