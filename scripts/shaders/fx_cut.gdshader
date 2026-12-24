shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 맞은 자리에 그어지는 베인 자국 (HitFx). 판의 가로 = 휘두른 방향
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 edge : source_color = vec4(0.2, 0.5, 1.0, 1.0);
uniform float k = 0.0;       // 0 → 1 그어졌다가 가늘어지며 사라진다
uniform float bend = 0.0;    // 휘어진 정도 (낫)
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y += bend * (p.x * p.x - 0.45);
	float grow = smoothstep(0.0, 0.22, k);
	float x = p.x * 0.5 + 0.5;
	float drawn = 1.0 - smoothstep(grow * 1.1 - 0.08, grow * 1.1, x);
	float gone = smoothstep(k * 1.5 - 0.75, k * 1.5 - 0.45, x);   // 먼저 그은 쪽부터 지워진다
	float lens = max(1.0 - p.x * p.x, 0.0);
	float w = lens * lens * mix(1.0, 0.18, smoothstep(0.15, 1.0, k));
	float jag = (fx_noise(vec2(p.x * 7.0 + seed, seed)) - 0.5) * 0.10 * lens;
	float d = abs(p.y + jag) / max(w, 0.001);
	float core = 1.0 - smoothstep(0.05, 0.17, d);
	float halo = pow(max(1.0 - d, 0.0), 1.7);
	float st = fx_noise(vec2(p.x * 2.5 + seed, p.y * 26.0));
	float a = clamp(core + halo * (0.75 + 0.6 * st), 0.0, 1.0) * drawn * gone * (1.0 - smoothstep(0.7, 1.0, k));
	vec3 col = mix(edge.rgb * edge.rgb, tint.rgb * tint.rgb, smoothstep(0.20, 0.85, halo));
	col = mix(col, mix(tint.rgb, vec3(1.0), 0.85), core);
	ALBEDO = col * (0.8 + 2.2 * core) * a;
	ALPHA = a * mix(0.92, 0.6, core);
}
