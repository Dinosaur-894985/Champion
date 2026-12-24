shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 휘두른 자리에 남는 칼빛 (SwingTrail). UV = (지난 비율 0 방금 ~ 1 사라짐, 날 끝 0 ~ 손잡이 쪽 1), UV2 = (지나온 거리, 이번에 휘두른 거리) m
#include "fx_noise.gdshaderinc"

uniform vec4 head : source_color = vec4(1.0, 0.95, 0.72, 1.0);
uniform vec4 tail : source_color = vec4(0.18, 0.55, 1.0, 1.0);
uniform float alpha = 0.9;
uniform float lines = 22.0;   // 결의 촘촘함 (클수록 가는 실 여러 가닥)
uniform float tear = 0.5;     // 뒤쪽이 찢어지는 정도 (불꽃·연기 같은 무기는 크게)
uniform float glow = 1.0;     // 날 끝 선의 밝기
uniform bool both = false;    // 날아가는 것의 꼬리: 양쪽 가장자리가 같다
uniform float seed = 0.0;

void fragment() {
	float age = UV.x;
	float v = both ? 1.0 - abs(UV.y * 2.0 - 1.0) : 1.0 - UV.y;
	float run = UV2.x;
	// 휘두른 방향으로 길게 늘어진 결
	float st = fx_noise(vec2(UV.y * lines + seed, run * 0.9)) * 0.65 + fx_noise(vec2(UV.y * lines * 2.7, run * 1.7 + seed)) * 0.35;
	float body = both ? smoothstep(0.0, 0.7, v) : pow(v, 1.35) * (1.0 - smoothstep(0.965, 1.0, v));
	float rim = both ? smoothstep(0.55, 1.0, v) : smoothstep(0.84, 0.94, v) * (1.0 - smoothstep(0.965, 1.0, v));
	float lead = (1.0 - smoothstep(0.0, 0.16, age)) * v;
	// 오래된 쪽부터, 안쪽부터 찢어진다
	float rip = fx_fbm(vec2(run * 3.2 + seed, UV.y * (4.0 + lines * 0.15)));
	float cut = smoothstep(0.12, 1.0, age) * mix(0.55, 1.05, tear);
	float keep = smoothstep(cut - 0.16, cut + 0.10, rip * 0.75 + v * 0.35);
	float old = pow(1.0 - age, 0.8);
	float start = smoothstep(0.0, 0.25, UV2.y);   // 휘두르기 시작한 끝은 뾰족하게 옅어진다
	float near = smoothstep(0.25, 0.75, length(VERTEX));   // 카메라 바로 앞은 지운다 (1인칭 화면을 덮지 않게)
	float a = clamp(body * (0.50 + 0.90 * st) + rim * 0.9 + lead * 0.35, 0.0, 1.0) * keep * old * start * near * alpha;
	// 색: 막 지나간 날은 하얗게 달아오르고, head 를 지나 tail 로 식는다
	vec3 mid = mix(head.rgb, tail.rgb, 0.42 + 0.58 * smoothstep(0.0, 0.40, age + (1.0 - v) * 0.45));
	vec3 deep = mid * mid * mid * 0.9;
	mid = mix(mid, mid * mid, 0.8);
	float h = clamp(rim * 0.75 * glow + lead * 0.55 + st * body * 0.45 - age * 0.45, 0.0, 1.0);
	vec3 col = mix(deep, mid, smoothstep(0.05, 0.45, h));
	col = mix(col, mix(mid, vec3(1.0), 0.65), smoothstep(0.55, 0.95, h));
	ALBEDO = col * (0.75 + 1.7 * h * h * glow) * a;
	ALPHA = a * mix(0.96, 0.62, h);
}
