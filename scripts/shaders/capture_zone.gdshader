shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// 점령 자리 (CaptureZone). wall=false: 바닥 원, wall=true: 둘레 빛 벽 (UV.x 둘레, UV.y 위 0 → 아래 0.5)
//   tint: 주인 색, tint2: 차지하는 팀 색, fill: 차지하는 정도 (가운데에서 퍼진다), alarm: 다투는 중

uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec4 tint2 : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform float fill = 0.0;
uniform float owned = 0.0;
uniform float alarm = 0.0;
uniform float flash = 0.0;
uniform float radius = 5.0;
uniform bool wall = false;

const vec3 INK = vec3(0.012, 0.022, 0.06);

// 밝은 바닥(B 항구의 흰 판, D 의 눈)에서도 색이 바래지 않게 짙게
vec3 deep(vec3 c) {
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	return clamp(mix(vec3(l), c, 1.45), 0.0, 1.0);
}

float band(float d, float w) {
	float aa = fwidth(d);
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

void fragment() {
	float a = 0.0;
	vec3 col = tint.rgb;
	if (wall) {
		float up = 1.0 - UV.y * 2.0;   // 원통 옆면은 UV.y 0~0.5
		float fade = pow(1.0 - up, 2.2);
		float lines = 0.72 + 0.28 * sin(UV.x * 6.2831853 * 24.0) * sin(up * 9.0 - TIME * 2.2);
		float foot = 1.0 - smoothstep(0.02, 0.06, up);
		a = fade * lines * (0.50 + 0.25 * owned + 0.30 * flash) + foot * 0.7;
		col = deep(mix(tint.rgb, tint2.rgb, step(UV.x, fill)));
		a *= 1.0 + alarm * 0.45 * sin(TIME * 9.0);
	} else {
		vec2 c = (UV * 2.0 - 1.0) * 1.02;
		float r = length(c);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(c.y, c.x);
		float m = r * radius;   // 미터
		// 바탕: 옅은 색. 차지하면 가운데에서 퍼진다
		float grow = step(r, sqrt(fill) * 0.95) * step(0.001, fill);
		col = deep(mix(tint.rgb, tint2.rgb, grow));
		a = 0.16 + 0.20 * owned + 0.20 * grow + 0.22 * smoothstep(0.55, 1.0, r);
		a += band(r - sqrt(fill) * 0.95, 0.008) * step(0.001, fill) * 0.8;
		// 바깥 두 줄 고리
		float ring = band(m - radius * 0.975, 0.09);
		float ring2 = band(m - radius * 0.975 + 0.32, 0.025);
		// 고리 안쪽을 도는 결속 매듭 (끊긴 띠 여덟)
		float k = fract((ang + TIME * (0.12 + alarm * 0.5)) / 6.2831853 * 8.0);
		float knot = band(m - radius * 0.975 + 0.62, 0.10) * step(0.2, k) * step(k, 0.8);
		// 가운데 마름모 문양
		float dia = (abs(c.x) + abs(c.y)) * radius;
		float mark = band(dia - 1.15, 0.07) + band(dia - 0.8, 0.03) + (1.0 - smoothstep(0.28, 0.34, dia));
		// 가운데로 모이는 물결
		float wave = pow(0.5 + 0.5 * sin(m * 2.4 + TIME * 2.0), 8.0) * 0.10 * (0.4 + owned);
		a += ring * 0.95 + ring2 * 0.6 + knot * 0.55 + mark * 0.8 + wave + flash * 0.4 * (1.0 - r);
		a *= 1.0 + alarm * 0.2 * sin(TIME * 9.0);
		// 고리·매듭·문양의 짙은 테두리
		float ink = max(band(m - radius * 0.975 + 0.12, 0.27), max(band(m - radius * 0.975 + 0.62, 0.17) * step(0.18, k) * step(k, 0.82),
				max(band(dia - 0.97, 0.34), 1.0 - smoothstep(0.38, 0.42, dia))));
		float line = max(max(ring, ring2), max(knot, mark));
		col = mix(col, INK, ink * (1.0 - line));
		a = max(a, ink * 0.62);
	}
	// 다투는 중: 금빛이 번갈아 비친다
	col = mix(col, vec3(1.0, 0.62, 0.12), alarm * (0.3 + 0.3 * sin(TIME * 6.0)) * step(0.08, dot(col, vec3(1.0))));
	ALBEDO = col * (1.0 + flash * 0.6);
	ALPHA = clamp(a, 0.0, 0.92);
}
