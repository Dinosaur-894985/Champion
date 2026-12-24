shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 반사 방벽: 깎은 유리 조각을 맞춘 둥근 거울.  UV2 = 가운데서 -1~1
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.1, 0.8, 1.0, 1.0);
uniform float amount = 1.0;
uniform float flash = 0.0;     // 튕겨 낼 때 가운데서 번지는 물결
uniform float open = 1.0;      // 0 → 1 가운데서부터 조각이 맞춰진다
uniform float clear = 0.0;     // 1 이면 가운데를 비운다 (1인칭에서 앞이 보이게)

void fragment() {
	vec2 p = UV2;
	float r = length(p);
	// 유리 조각 (보로노이): 가장 가까운 칸과 둘째 칸
	vec2 q = p * 3.1 + 4.0;
	vec2 i = floor(q);
	vec2 f = fract(q);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + fx_hash2(i + g) * 0.85 - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = i + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float cell = fx_hash(id + 3.7);
	float line = 1.0 - smoothstep(0.02, 0.08, d2 - d1);
	// 조각마다 다른 기울기로 빛을 받는다: 비스듬한 빛 띠가 조각 경계에서 어긋나며 지나간다
	float glide = fract(p.x * 0.35 + p.y * 0.55 + cell * 0.35 - TIME * 0.9);
	float gleam = smoothstep(0.80, 0.92, glide) * (1.0 - smoothstep(0.94, 1.0, glide));
	float when = smoothstep(r - 0.15, r + 0.15, open * 1.25);
	float ang = atan(p.y, p.x) / TAU;
	float body = 1.0 - smoothstep(0.86, 0.90, r);
	float rim = smoothstep(0.88, 0.92, r) * (1.0 - smoothstep(0.96, 1.0, r)) * (1.0 - 0.55 * clear);
	float arc = step(0.30, fract(ang * 3.0 + TIME * 0.7));
	float rim2 = smoothstep(0.78, 0.795, r) * (1.0 - smoothstep(0.815, 0.83, r)) * arc * (1.0 - 0.4 * clear);
	float wave = flash * (1.0 - smoothstep(0.0, 0.25, abs(r - (1.0 - flash) * 1.15)));
	float edge = 0.35 + 0.65 * r * r;
	float hollow = 1.0 - clear * (1.0 - smoothstep(0.35, 0.85, r));
	float al = clamp((0.28 + 0.40 * cell) * edge + line * (0.25 + 0.45 * edge) + gleam * 0.55 + wave * 0.7, 0.0, 1.0) * body * hollow;
	al = clamp(al * when + rim + rim2 * 0.8, 0.0, 1.0) * amount;
	float h = clamp((0.12 + 0.34 * cell + line * 0.30 + gleam * 0.50 + wave * 0.6) * body + rim * 0.80 + rim2 * 0.62, 0.0, 1.05);
	ALBEDO = fx_heat(h, tint.rgb) * (0.65 + 1.6 * h * h) * al;
	ALPHA = al * 0.85;
}
