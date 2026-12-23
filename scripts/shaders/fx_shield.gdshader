shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 육각 조각으로 짜인 빛 방패.  UV2 = 가운데서 몇 칸인지 (-1~1, 가장자리 = 큰 육각형의 변)
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.3, 1.0);
uniform float amount = 1.0;
uniform float flash = 0.0;     // 막거나 밀 때 가운데서 번지는 물결
uniform float open = 1.0;      // 0 → 1 가운데서부터 조각이 맞춰진다
uniform float clear = 0.0;     // 1 이면 가운데를 비운다 (1인칭에서 앞이 보이게)

float hex_r(vec2 p) {
	p = abs(p);
	return max(p.x * 0.866 + p.y * 0.5, p.y);
}

void fragment() {
	vec2 p = UV2;
	float R = hex_r(p);
	// 작은 육각 칸
	vec2 g = p * 4.4;
	vec2 s = vec2(1.7320508, 1.0);
	vec2 h1 = mod(g, s) - s * 0.5;
	vec2 h2 = mod(g - s * 0.5, s) - s * 0.5;
	vec2 c = dot(h1, h1) < dot(h2, h2) ? h1 : h2;
	vec2 id = g - c;
	vec2 ac = abs(c);
	float hd = 0.5 - max(ac.y, ac.x * 0.8660254 + ac.y * 0.5);   // 칸 변까지 거리
	float line = 1.0 - smoothstep(0.015, 0.06, hd);
	float cell = fx_hash(floor(id * 7.0 + 0.5));
	float when = smoothstep(length(id) / 4.4 - 0.12, length(id) / 4.4 + 0.12, open * 1.25);
	float beat = 0.5 + 0.5 * sin(TIME * 3.0 + cell * 6.28);
	float rim = smoothstep(0.89, 0.95, R) * (1.0 - smoothstep(0.97, 1.0, R));
	float rim2 = smoothstep(0.80, 0.815, R) * (1.0 - smoothstep(0.83, 0.845, R));
	float body = 1.0 - smoothstep(0.90, 0.95, R);
	float wave = flash * (1.0 - smoothstep(0.0, 0.22, abs(length(p) - (1.0 - flash) * 1.2)));
	float edge = 0.25 + 0.75 * R * R;
	float hollow = 1.0 - clear * (1.0 - smoothstep(0.35, 0.85, R));
	float al = clamp((0.24 + 0.30 * beat * cell) * body * edge + line * body * (0.18 + 0.5 * edge) + wave * body * 0.7, 0.0, 1.0) * hollow;
	al = clamp(al * when + rim + rim2 * 0.6, 0.0, 1.0) * amount;
	float h = clamp(line * 0.55 * body + rim * 0.98 + rim2 * 0.6 + wave * 0.6 + 0.14 + 0.34 * cell * beat, 0.0, 1.05);
	vec3 col = mix(tint.rgb * tint.rgb, tint.rgb, smoothstep(0.1, 0.6, h));   // 불빛 색으로 붉어지지 않게
	col = mix(col, vec3(1.0, 0.96, 0.86), smoothstep(0.8, 1.05, h));
	ALBEDO = col * (0.6 + 1.7 * h * h) * al;
	ALPHA = al * 0.85;
}
