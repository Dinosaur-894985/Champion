// 스킬·필살기 문양 하나로 여러 모양 (SkillFx.sigil / make_mark).
//   style 0: 필살기 발동 마법진 — 고리 두 줄, 거꾸로 도는 끊긴 고리, 가운데 별(삼각형 둘), 바깥 빛 번짐
//   style 1: 철벽 — 육각 무늬 띠가 있는 방패 고리
//   style 2: 표식 조준 문양 — 네 갈래 꺾쇠가 조여 들고 가운데 마름모 (billboard 로 늘 화면을 본다)
// amount: 밝기(0 이면 안 보임), spin: 도는 각도, open: 0 → 1 로 펼쳐지는 정도

#include "res://scripts/shaders/fx_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform vec4 tint2 : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform int style = 0;
uniform float amount = 1.0;
uniform float spin = 0.0;
uniform float open = 1.0;
uniform bool billboard = false;

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
				vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
				vec4(0.0, 0.0, 0.0, 1.0));
	}
}

float line_d(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float band(float d, float w) {
	return 1.0 - smoothstep(w * 0.4, w, abs(d));
}

vec2 rot(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// 정다각형(삼각형 등) 테두리까지 거리
float poly_edge(vec2 p, float n, float r) {
	float a = atan(p.y, p.x);
	float seg_a = 6.2831853 / n;
	float k = cos(floor(0.5 + a / seg_a) * seg_a - a) * length(p);
	return k - r;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(c.y, c.x);
	float a = 0.0;
	float hot = 0.0;   // 하얗게 빛나는 쪽
	float o = clamp(open, 0.0, 1.0);
	if (style == 0) {
		float R = 0.86 * mix(0.35, 1.0, o);
		a += band(r - R, 0.035) * 1.0;
		a += band(r - R * 0.88, 0.02) * 0.7;
		// 끊긴 고리 (룬 자리): 거꾸로 돈다
		float da = fract((ang - spin * 0.6) / 6.2831853 * 18.0);
		float dash = step(0.18, da) * step(da, 0.72);
		a += band(r - R * 0.77, 0.045) * dash * 0.85;
		// 바깥 눈금 36개
		float ta = fract((ang + spin * 0.3) / 6.2831853 * 36.0);
		a += (1.0 - smoothstep(0.06, 0.14, abs(ta - 0.5) * 2.0 - 0.8)) * step(R * 1.0, r) * step(r, R * 1.07) * 0.5;
		// 가운데 별: 삼각형 둘이 서로 반대로 돈다
		vec2 p1 = rot(c, spin);
		vec2 p2 = rot(c, -spin * 0.7 + 3.14159);
		a += band(poly_edge(p1, 3.0, R * 0.34), 0.03) * 0.95;
		a += band(poly_edge(p2, 3.0, R * 0.34), 0.03) * 0.95;
		a += band(r - R * 0.25, 0.02) * 0.6;
		hot = band(r - R, 0.02) + band(r - R * 0.25, 0.015);
		// 안쪽 은은한 빛
		a += (1.0 - smoothstep(0.0, R, r)) * 0.18;
		a += band(r - R, 0.25) * 0.25;
	} else if (style == 1) {
		float R = 0.8 * mix(0.5, 1.0, o);
		a += band(r - R, 0.04);
		a += band(r - R * 0.72, 0.03) * 0.8;
		// 고리 사이 육각 무늬
		if (r > R * 0.72 && r < R) {
			vec2 q = vec2(ang * 3.0 + spin, r * 9.0);
			vec2 h = vec2(1.0, 1.732);
			vec2 g1 = mod(q, h) - h * 0.5;
			vec2 g2 = mod(q - h * 0.5, h) - h * 0.5;
			vec2 g = dot(g1, g1) < dot(g2, g2) ? g1 : g2;
			float hex = max(abs(g.x) * 0.866 + abs(g.y) * 0.5, abs(g.y));
			a += smoothstep(0.38, 0.47, hex) * 0.75 + 0.15;
		}
		hot = band(r - R, 0.02);
		a += (1.0 - smoothstep(0.0, R, r)) * 0.12;
	} else {
		// 표식: 네 갈래 꺾쇠가 조여 들고, 가운데 마름모가 돈다
		vec2 p = rot(c, spin * 0.5);
		float k = mix(0.95, 0.62, o);
		for (int i = 0; i < 4; i++) {
			vec2 q = rot(p, float(i) * 1.5707963);
			vec2 cn = vec2(k, k) * 0.72;
			a += band(line_d(q, cn, cn - vec2(0.24, 0.0)), 0.06);
			a += band(line_d(q, cn, cn - vec2(0.0, 0.24)), 0.06);
		}
		vec2 d = rot(c, -spin);
		float dia = abs(d.x) + abs(d.y);
		a += band(dia - 0.2, 0.06) * 1.0;
		a += (1.0 - smoothstep(0.05, 0.1, dia)) * 1.0;
		a += band(r - k * 0.9, 0.025) * 0.55;
		hot = (1.0 - smoothstep(0.05, 0.1, dia));
		a += band(r - 0.25, 0.4) * 0.12;
	}
	float h = clamp(a * 0.62 + clamp(hot, 0.0, 1.0) * 0.45, 0.0, 1.05);
	vec3 col = mix(fx_heat(h, tint.rgb), tint2.rgb, clamp(hot, 0.0, 1.0) * 0.45);
	ALBEDO = col * (0.8 + 1.3 * h * h);
	ALPHA = clamp(a * amount, 0.0, 1.0);
}
