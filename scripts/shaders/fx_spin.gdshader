shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 빙빙 도는 원판: 날이 지나간 빛의 꼬리(arms 개)와 결 무늬.  UV2 = 가운데서 -1~1
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.4, 1.0, 0.6, 1.0);
uniform float phase = 0.0;     // 첫 날의 각도 (라디안)
uniform float arms = 3.0;
uniform float band = 0.86;     // 날이 도는 반지름 (0~1)
uniform float band_w = 0.10;   // 꼬리 두께
uniform float tail = 3.0;      // 클수록 꼬리가 짧다
uniform float fill = 0.5;      // 안쪽 결 무늬 진하기
uniform float twist = 3.0;     // 안쪽 결이 휘감기는 정도
uniform float amount = 1.0;
uniform float flash = 0.0;     // 막아냈을 때 번쩍

void fragment() {
	float r = length(UV2);
	float turn = atan(UV2.y, UV2.x) / TAU;
	float s = fract((phase / TAU - turn) * arms);   // 날 바로 뒤 0 → 다음 날 앞 1
	float lag = exp(-s * tail) * smoothstep(0.0, 0.03, s);
	float w = band_w * (0.30 + 0.70 * lag);
	float ring = 1.0 - smoothstep(w * 0.4, w, abs(r - band));
	float edge = ring * (0.25 + 0.75 * lag);
	// 안쪽: 소용돌이로 휘감기는 결
	float u = turn - phase / TAU + r * twist * 0.16;
	float st = fx_wrap(u, r * 3.0, 22.0) * 0.55 + fx_wrap(u, r * 7.0 + 3.0, 60.0) * 0.45;
	float inside = smoothstep(0.05, 0.35, r) * (1.0 - smoothstep(band - band_w, band + band_w * 0.4, r));
	float grain = smoothstep(0.40, 0.72, st) * inside * (0.30 + 0.70 * r) * fill;
	float haze = inside * r * r * fill * 0.22;
	float al = clamp(edge + grain * 0.8 + haze + flash * inside * 0.35, 0.0, 1.0) * amount;
	float h = clamp(edge * 0.95 + grain * 0.62 + haze + flash * 0.4, 0.0, 1.05);
	ALBEDO = fx_heat(h, tint.rgb) * (0.6 + 1.8 * h * h) * al;
	ALPHA = al * mix(0.95, 0.7, h);
}
