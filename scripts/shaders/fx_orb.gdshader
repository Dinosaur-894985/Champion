shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 날아가는 마력 구슬: 늘 나를 보는 판에 그린, 안에서 소용돌이치는 빛 덩어리
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.5, 0.7, 1.0, 1.0);
uniform float power = 0.0;   // 1 = 모아 쏜 큰 구슬

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x) / TAU + 0.5;
	float swirl = fx_wrap(ang + r * 0.9 - TIME * 1.1, r * 3.0 - TIME * 2.4, 5.0);
	float ball = 1.0 - smoothstep(0.38, 0.50, r + (swirl - 0.5) * 0.10);
	float shell = smoothstep(0.24, 0.44, r) * ball;
	float core = 1.0 - smoothstep(0.05, 0.24, r);
	float arms = pow(max(1.0 - r, 0.0), 2.2) * smoothstep(0.35, 0.8, swirl);
	float ray = (1.0 - smoothstep(0.0, 0.05, min(abs(p.x), abs(p.y)))) * pow(max(1.0 - r, 0.0), 2.0) * (0.35 + 0.65 * power);
	float halo = pow(max(1.0 - r, 0.0), 3.0);
	float h = clamp(core + shell * swirl * 0.7 + ray * 0.6, 0.0, 1.0);
	float a = clamp(ball * (0.55 + 0.45 * swirl) + arms * 0.8 + halo * 0.5 + ray, 0.0, 1.0);
	ALBEDO = fx_heat(0.35 + 0.7 * h, tint.rgb) * (0.7 + 2.2 * h * h) * a;
	ALPHA = a * mix(0.85, 0.55, h);
}
