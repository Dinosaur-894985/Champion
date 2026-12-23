shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 금을 따라 양옆으로 갈라지며 달려 나가는 빛의 벽.  UV = (앞으로 0~1, 높이 0~1)
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.26, 1.0);
uniform float front = 0.0;     // 0~1+ 어디까지 갔나
uniform float fade = 1.0;
uniform float length_m = 8.0;
uniform float seed = 0.0;

void fragment() {
	float x = UV.x * length_m;
	float behind = (front - UV.x) * length_m;     // 앞머리에서 얼마나 뒤인가 (m)
	float n = fx_fbm(vec2(x * 1.5 + seed, UV.y * 2.2 - TIME * 5.0));
	float streak = fx_noise(vec2(x * 7.0 + seed, UV.y * 1.2 - TIME * 9.0));
	// 앞머리가 가장 높고, 지나간 곳은 낮게 잦아든다
	float top = 1.0 * exp(-max(behind, 0.0) * 0.34) * smoothstep(-0.05, 0.9, behind) * (0.55 + 0.45 * smoothstep(0.0, 0.25, UV.x));
	top *= 0.55 + 0.75 * n;
	float v = 1.0 - UV.y / max(top * (0.35 + 0.65 * fade), 0.001);
	float a = smoothstep(0.0, 0.45, v) * step(0.0, behind);
	a *= mix(0.55, 1.0, streak) * smoothstep(0.0, 0.35, fade) * COLOR.a;
	float h = clamp(v * 0.62 + streak * 0.25 - (1.0 - fade) * 0.45, 0.0, 1.0);
	ALBEDO = fx_heat(h, tint.rgb) * (0.5 + 1.7 * h * h) * a;
	ALPHA = a * mix(0.85, 0.35, h);
}
