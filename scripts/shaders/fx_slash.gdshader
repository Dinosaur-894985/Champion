shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 크게 내려벤 호 모양 검기.  UV = (휘두른 쪽 0~1, 안쪽 0 ~ 칼끝 1)
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.26, 1.0);
uniform float head = 0.0;    // 칼이 어디까지 왔나 0~1
uniform float fade = 1.0;    // 1 → 0 가장자리부터 찢어지며 사라진다
uniform float seed = 0.0;
uniform bool even = false;   // 날아가는 초승달: 가운데가 두껍고 양끝이 가늘다

void fragment() {
	float behind = head - UV.x;
	float st = fx_noise(vec2(UV.y * 26.0 + seed, UV.x * 2.0)) * 0.6 + fx_noise(vec2(UV.y * 70.0, UV.x * 4.0 + seed)) * 0.4;
	float body = pow(UV.y, 1.6) * (1.0 - smoothstep(0.93, 1.0, UV.y));
	float rim = smoothstep(0.80, 0.93, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
	float ends = smoothstep(0.0, 0.22, UV.x);
	if (even) {
		behind = 0.12;
		ends = 1.0;
		float moon = sin(UV.x * PI);
		float inner = 1.0 - moon * 0.9;     // 안쪽 가장자리가 가운데서 가장 깊다
		body *= smoothstep(inner, inner + 0.5, UV.y);
		rim *= smoothstep(0.0, 0.25, moon);
	}
	float tail = exp(-max(behind, 0.0) * 1.3) * step(0.0, behind) * ends;
	float tear = fx_fbm(vec2(UV.x * 5.0 + seed, UV.y * 9.0));
	float keep = smoothstep((1.0 - fade) * 1.05 - 0.12, (1.0 - fade) * 1.05 + 0.10, tear * 0.8 + UV.y * 0.25);
	float lead = (1.0 - smoothstep(0.0, 0.10, behind)) * step(0.0, behind) * UV.y;
	float a = clamp(body * (0.35 + 0.85 * st) + rim + lead, 0.0, 1.0) * tail * keep;
	float h = clamp(0.20 + body * st * 0.55 + rim * 0.5 + lead * 0.5 - (1.0 - fade) * 0.45, 0.0, 1.0);
	ALBEDO = fx_heat(h, tint.rgb) * (0.5 + 1.9 * h * h) * a;
	ALPHA = a * mix(0.95, 0.6, h);
}
