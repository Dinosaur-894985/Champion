shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// 스킬 잔상: 몸 모양 그대로 멈춘 빛 껍데기. 가장자리가 밝고, 사라질 때 결을 따라 타들어 가듯 흩어진다.
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.65, 0.55, 1.0, 1.0);
uniform float fade = 1.0;        // 1 → 0 으로 사라진다
uniform float lines = 0.0;       // 0 이면 줄 없음, 1 이면 테이프 줄무늬
uniform float flow = 1.0;        // 줄이 흐르는 쪽 (+ 위, - 아래)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fr = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = fr * fr;
	float band = 1.0;
	if (lines > 0.0) {
		float s = fract(wpos.y * 9.0 - TIME * 3.0 * flow);
		band = mix(1.0, 0.45 + 0.9 * smoothstep(0.55, 0.9, s), lines);
	}
	float n = fx_noise(vec2(wpos.x + wpos.z, wpos.y) * 9.0) * 0.6 + fx_noise(vec2(wpos.x - wpos.z, wpos.y + 3.0) * 21.0) * 0.4;
	float lit = clamp(fade * 2.4, 0.0, 1.2);
	float keep = smoothstep(n - 0.12, n + 0.12, lit);
	float burn = keep * (1.0 - smoothstep(n + 0.05, n + 0.30, lit));   // 타들어 가는 가장자리
	float al = clamp((0.22 + 0.95 * rim) * band * min(fade * 1.3, 1.0) + burn * 0.5, 0.0, 0.92) * keep;
	float h = clamp(0.22 + rim * 0.72 * band + burn * 0.45, 0.0, 1.0);
	ALBEDO = fx_heat(h, tint.rgb) * (0.75 + 1.2 * h * h) * al;
	ALPHA = al * mix(0.95, 0.75, h);
}
