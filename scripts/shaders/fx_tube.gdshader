shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 둥근 벽.  UV = (한 바퀴 0~1, 아래 0 ~ 위 1)
//   mode 0 회오리: 결이 비스듬히 감아 올라간다    mode 1 파동: 바닥에서 솟아 위가 너울거리는 고리
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.4, 1.0, 0.9, 1.0);
uniform int mode = 0;
uniform float fade = 1.0;
uniform float spin = 1.5;      // 도는 빠르기 (초당 바퀴)
uniform float twist = 0.9;     // 위로 갈수록 휘감기는 정도
uniform float seed = 0.0;

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float al;
	float h;
	if (mode == 0) {
		float u = UV.x + UV.y * twist + TIME * spin;
		float n = fx_wrap(u, UV.y * 2.5 - TIME * 1.3 + seed, 7.0);
		float f = fx_wrap(u * 1.0, UV.y * 7.0 - TIME * 2.6 + seed, 21.0);
		float line = smoothstep(0.50, 0.80, n * 0.6 + f * 0.4);
		float wisp = smoothstep(0.66, 0.9, f) * n;
		float ends = smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y + (f - 0.5) * 0.3));
		al = clamp(line * 0.72 + wisp * 0.8 + 0.07, 0.0, 1.0) * ends * smoothstep(0.02, 0.45, face) * fade;
		h = clamp(line * 0.62 + wisp * 0.65, 0.0, 1.0);
	} else {
		float n = fx_wrap(UV.x, UV.y * 1.6 - TIME * 3.4 + seed, 16.0) * 0.6 + fx_wrap(UV.x, UV.y * 2.6 - TIME * 6.0 + seed, 44.0) * 0.4;
		float top = (0.35 + 0.9 * n) * (0.3 + 0.7 * fade);
		float v = 1.0 - UV.y / max(top, 0.001);
		al = smoothstep(0.0, 0.5, v) * smoothstep(0.0, 0.4, fade) * (0.55 + 0.45 * n);
		h = clamp(v * 0.75 + (n - 0.5) * 0.5 - (1.0 - fade) * 0.5, 0.0, 1.0);
	}
	ALBEDO = fx_heat(h, tint.rgb) * (mix(0.95, 0.55, fx_warm(tint.rgb)) + 1.6 * h * h) * al;
	ALPHA = al * mix(0.95, 0.6, h);
}
