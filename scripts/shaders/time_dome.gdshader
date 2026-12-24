shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 둥근 막 (시간 감속 구역, 철벽 껍데기, 퍼지는 파동): 안에서 봐도 보인다.
// 가장자리와 바닥에 닿는 곳이 밝고, 물결 같은 결이 천천히 흐른다. hex 가 1 이면 육각 판이 맞물린 껍데기 (철벽).
#include "fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.2, 0.5, 1.0, 1.0);
uniform float fade = 1.0;       // 1 → 0 으로 사라진다
uniform float flow = -0.25;     // 결이 흐르는 쪽과 빠르기
uniform float hex = 0.0;
uniform float flash = 0.0;
uniform float density = 1.0;    // 결 촘촘함
uniform float base = 0.08;      // 정면으로 봐도 남는 옅은 막
uniform float foot = 0.0;       // 1 이면 바닥(y = 0)에 닿는 둘레가 밝다

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float fr = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float R = max(length(lpos), 0.001);
	vec3 n = lpos / R;
	float turn = atan(n.z, n.x) / TAU;
	float rim = fr * fr * fr;
	float al;
	float h;
	if (hex > 0.0) {
		vec2 g = vec2(turn * 12.0 * 1.7320508, n.y * 5.0);   // 한 바퀴에 꼭 맞는 육각 칸
		vec2 s = vec2(1.7320508, 1.0);
		vec2 h1 = mod(g, s) - s * 0.5;
		vec2 h2 = mod(g - s * 0.5, s) - s * 0.5;
		vec2 c = dot(h1, h1) < dot(h2, h2) ? h1 : h2;
		vec2 ac = abs(c);
		float hd = 0.5 - max(ac.y, ac.x * 0.8660254 + ac.y * 0.5);
		float line = 1.0 - smoothstep(0.02, 0.09, hd);
		float pole = 1.0 - smoothstep(0.72, 0.92, abs(n.y));   // 위아래 끝은 칸이 뭉개져서 비운다
		float beat = 0.5 + 0.5 * sin(TIME * 7.0 - n.y * 5.0);
		al = base + rim * 0.8 + line * pole * (0.45 + 0.35 * beat) + flash * 0.45;
		h = clamp(rim * 0.75 + line * pole * (0.60 + 0.30 * beat) + 0.2 + flash * 0.4, 0.0, 1.05);
	} else {
		float t = TIME * flow;
		float a = fx_wrap(turn + t * 0.05, n.y * 3.0 * density - t, 14.0);
		float b = fx_wrap(turn - t * 0.07, n.y * 4.0 * density + t * 0.7 + 9.0, 23.0);
		float web = 1.0 - smoothstep(0.0, 0.07, abs(a - b));    // 두 결이 만나는 선: 물비늘
		float low = foot * (1.0 - smoothstep(0.0, 0.10, abs(n.y)));
		al = base + rim * 0.75 + web * (0.16 + 0.35 * fr) + low * (0.35 + 0.35 * a) + flash * 0.4;
		h = clamp(0.18 + rim * 0.70 + web * 0.42 + low * 0.55 + flash * 0.4, 0.0, 1.05);
	}
	al = clamp(al * fade, 0.0, 0.95);
	ALBEDO = fx_heat(h, tint.rgb) * (0.75 + 1.4 * h * h) * al;
	ALPHA = al * mix(0.95, 0.7, h);
}
