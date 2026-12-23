shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 거인의 칼 빛 칼날: 하얀 칼몸 + 금빛 테두리 + 위로 타오르는 불길.  UV = (폭 0~1, 밑동 0 ~ 끝 1)
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.26, 1.0);
uniform float power = 0.0;     // 모은 정도 0~1
uniform float flash = 0.0;     // 단계가 오를 때 번쩍
uniform float fade = 1.0;

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float y = UV.y;
	float n = fx_fbm(vec2(UV.x * 5.0, y * 3.5 - TIME * 3.4));
	float n2 = fx_noise(vec2(UV.x * 13.0, y * 7.0 - TIME * 6.5));
	// 칼몸: 끝으로 갈수록 뾰족
	float w = 0.27 * (1.0 - smoothstep(0.80, 0.97, y)) * smoothstep(-0.02, 0.2, y);
	float core = 1.0 - smoothstep(w * 0.55, w + 0.02, x);
	float rim = smoothstep(w * 0.55, w * 0.95, x) * (1.0 - smoothstep(w, w + 0.10, x));
	// 불길: 모을수록 넓게 일렁인다
	float fw = (w + 0.12) + (0.38 + 0.55 * power) * n;
	float flame = (1.0 - smoothstep(fw * 0.45, fw, x)) * smoothstep(0.0, 0.3, y) * (1.0 - smoothstep(0.86, 1.0, y + (n2 - 0.5) * 0.12));
	float vein = smoothstep(0.62, 0.9, n2) * core;
	float a = clamp(max(core, flame * (0.45 + 0.45 * n2)), 0.0, 1.0) * fade;
	float h = clamp(core * (0.60 + 0.16 * power) + rim * 0.10 + flame * 0.42 + vein * 0.3 + flash * 0.5, 0.0, 1.0);
	ALBEDO = fx_heat(h, tint.rgb) * (0.55 + 1.6 * h * h + flash * 1.2) * a;
	ALPHA = a * mix(0.55, 0.85, core);
}
