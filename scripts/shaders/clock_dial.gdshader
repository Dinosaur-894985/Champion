shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 되감기 도착 자리: 바닥에 뜨는 시계 문양. 눈금 12개, 바늘 두 개가 거꾸로 돈다.
// spin: 바늘 각도(라디안), amount: 밝기, close: 1 이면 고리가 안으로 조여 든다

#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.65, 0.55, 1.0, 1.0);
uniform vec4 tint2 : source_color = vec4(0.45, 0.95, 1.0, 1.0);
uniform float spin = 0.0;
uniform float amount = 1.0;
uniform float close = 0.0;
uniform float thin = 1.0;     // 줄 굵기 배수 (넓은 구역은 가늘게)

float seg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return 1.0 - smoothstep(w * 0.5, w, length(pa - ba * h));
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(c.y, c.x);
	// 바깥 고리 두 줄
	float ring_r = mix(0.9, 0.55, close);
	float ring = 1.0 - smoothstep(0.0, 0.035 * thin, abs(r - ring_r));
	ring += (1.0 - smoothstep(0.0, 0.02 * thin, abs(r - ring_r + 0.1))) * 0.6;
	// 눈금 12개 (3·6·9·12 시는 길게)
	float step_a = 6.2831853 / 12.0;
	float tick_a = ang + spin * 0.15;
	float idx = floor(tick_a / step_a + 0.5);
	float arc = abs(tick_a - idx * step_a) * r;
	float big = abs(mod(idx, 3.0)) < 0.5 ? 1.0 : 0.0;
	float outer = ring_r - 0.12;
	float inner = outer - mix(0.08, 0.17, big);
	float ticks = (1.0 - smoothstep(0.012 * thin, 0.024 * thin, arc)) * step(inner, r) * step(r, outer);
	// 바늘: 긴 바늘은 빨리, 짧은 바늘은 천천히 거꾸로
	vec2 h1 = vec2(cos(spin), sin(spin)) * ring_r * 0.72;
	vec2 h2 = vec2(cos(spin * 0.25 + 1.2), sin(spin * 0.25 + 1.2)) * ring_r * 0.45;
	float hands = max(seg(c, vec2(0.0), h1, 0.04 * thin), seg(c, vec2(0.0), h2, 0.06 * thin));
	// 바늘이 지나간 자리에 남는 부채꼴 빛
	float sweep = fract((ang - spin) / 6.2831853);
	float trail = smoothstep(0.75, 1.0, sweep) * step(r, ring_r) * 0.35;
	float hub = 1.0 - smoothstep(0.03 * thin, 0.06 * thin, r);
	// 바깥에서 거꾸로 도는 톱니 고리와 바닥에 번지는 빛
	float gear = fract(ang / TAU * 48.0 - spin * 0.9);
	float teeth = step(0.45, gear) * smoothstep(ring_r + 0.03, ring_r + 0.04, r) * (1.0 - smoothstep(ring_r + 0.075, ring_r + 0.085, r));
	float halo = exp(-abs(r - ring_r) * 11.0);
	float dust = fx_wrap(ang / TAU + spin * 0.03, r * 6.0, 18.0);
	float haze = step(r, ring_r) * (0.10 + 0.22 * dust * r);
	float a = clamp(ring * 0.95 + ticks * 0.9 + hands + trail * (0.6 + 0.8 * dust) + hub + teeth * 0.7 + halo * 0.35 + haze, 0.0, 1.0);
	float hot = max(hands, hub);
	float h = clamp(ring * 0.80 + ticks * 0.70 + hot * 0.74 + teeth * 0.6 + trail * 0.8 + halo * 0.25 + 0.2, 0.0, 1.05);
	a *= smoothstep(1.0, 0.94, r) * clamp(amount, 0.0, 1.0);
	vec3 col = fx_heat(h, mix(tint.rgb, tint2.rgb, hot * 0.6));
	ALBEDO = col * (0.75 + 1.5 * h * h) * max(amount, 1.0) * a;
	ALPHA = a * mix(0.95, 0.75, h);
}
