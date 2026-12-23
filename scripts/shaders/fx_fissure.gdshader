shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 갈라진 바닥: 가운데 굵은 금 + 둘레 잔금이 하얗게 달아올랐다가 금빛 → 주황 → 검게 식는다.
// UV2 = (옆으로 몇 m, 앞으로 몇 m).  radial 이면 발밑에서 둥글게 퍼지는 금 (모으는 동안)
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.26, 1.0);
uniform float front = 0.0;     // 어디까지 갈라졌나 (m)
uniform float length_m = 8.0;
uniform float half_w = 1.2;
uniform float heat = 1.0;      // 1 달아오름 → 0 식음
uniform float amount = 1.0;
uniform float seed = 0.0;
uniform bool radial = false;

void fragment() {
	vec2 p = UV2;
	vec2 q = p + seed * vec2(3.1, 17.3);
	vec2 warp = vec2(fx_noise(q * 2.3), fx_noise(q * 2.3 + 31.0)) - 0.5;
	float web = fx_cracks(q * 1.35 + warp * 0.7);
	float core = 0.0;
	float reach;
	float open;
	if (radial) {
		float r = length(p);
		reach = 1.0 - smoothstep(front * 0.45, front, r + warp.x * 0.5);
		open = reach;
		core = 1.0 - smoothstep(0.0, 0.35 * front, r);
	} else {
		float y = p.y;
		// 가운데 금은 들쭉날쭉 꺾이며 나아간다
		float c = (fx_noise(vec2(q.y * 0.75, seed)) - 0.5) * 0.55 + (abs(fract(q.y * 1.15) - 0.5) - 0.25) * 0.34
				+ (fx_noise(vec2(q.y * 5.0, 9.0)) - 0.5) * 0.12;
		float d = abs(p.x - c);
		float taper = smoothstep(-0.1, 0.8, y) * (1.0 - smoothstep(length_m * 0.72, length_m, y));
		float w = half_w * (0.055 + 0.085 * fx_noise(vec2(q.y * 1.7, 4.0))) * (0.25 + 0.75 * taper);
		core = 1.0 - smoothstep(w * 0.45, w, d);
		float side = d / half_w;
		reach = (1.0 - smoothstep(0.35, 1.0, side + warp.x * 0.4)) * (0.35 + 0.65 * taper);
		open = 1.0 - smoothstep(front - 0.5, front, y + warp.y * 0.6);
		reach *= open * smoothstep(-0.1, 0.9, y + warp.x);
	}
	float line = (1.0 - smoothstep(0.0, 0.035 + 0.07 * reach, web)) * smoothstep(0.08, 0.5, reach);
	float crack = max(core * open, line * 0.85);
	float edge = smoothstep(0.0, 0.5, reach);
	// 식을수록 가는 금부터 꺼진다
	float h = crack * (heat * 1.15 - (1.0 - crack) * 0.35 + (fx_noise(q * 6.0 + TIME * 0.7) - 0.5) * 0.25 * heat);
	h = clamp(h, 0.0, 1.0);
	float halo = reach * reach * heat * heat * 0.20;
	float burn = max(crack * 0.92, edge * (0.42 + 0.50 * fx_fbm(q * 2.6)) * (radial ? 0.7 : 1.0));
	vec3 col = fx_heat(h, tint.rgb) * h * (0.6 + 2.2 * h) + tint.rgb * mix(vec3(0.8), vec3(1.0, 0.5, 0.22), fx_warm(tint.rgb)) * halo;
	// 그을음(덮기) 위에 빛(더하기)
	ALBEDO = (vec3(0.035, 0.024, 0.02) * burn + col) * amount * COLOR.a;
	ALPHA = clamp(burn * amount * COLOR.a, 0.0, 1.0);
}
