shader_type spatial;
// 아주 먼 풍경 띠 (산맥·섬·도시 윤곽). 경기장을 빙 두른 둥근 띠 하나에 윤곽을 그려 넣는다.
// 빛 계산 없이 색만 (멀리 있어 공기에 묻힌 색), 안개는 직접 섞는다. 띠 하나가 한 번 그리기.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform int style = 0;              // 0 산맥(뾰족), 1 언덕(둥긂), 2 도시(계단), 3 떠 있는 섬, 4 평평한 탁자 바위
uniform float repeat_count = 3.0;   // 한 바퀴에 무늬 몇 번 (정수: 이음매 없음)
uniform float base_h = 0.25;        // 윤곽 높이 (띠 높이 대비 0~1)
uniform float amp = 0.45;
uniform float seed = 0.0;
uniform vec3 color : source_color = vec3(0.5, 0.55, 0.7);
uniform vec3 haze : source_color = vec3(0.85, 0.9, 0.95);
uniform float haze_amt = 0.5;       // 멀수록 크게
uniform vec3 cap_color : source_color = vec3(1.0);
uniform float cap = 0.0;            // 산꼭대기 눈 (0 이면 없음)
uniform vec3 sun_dir = vec3(0.0, 0.6, 0.8);
uniform float band_bottom = -150.0;   // 띠 아래·위 높이 (m, 세상 좌표)
uniform float band_top = 330.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
uniform float sun_side = 0.12;      // 해 쪽 비탈은 밝게

float n1(float u, float f, float off) {
	return textureLod(noise_tex, vec2(u * f, 0.5 + off + seed), 0.0).r;
}

float profile(float u) {
	float R = repeat_count;
	if (style == 0) {   // 뾰족한 산맥: 능선 모양(1 - |2n-1|) 여러 겹
		float big = n1(u, R * 0.5 + 0.5, 0.41);
		float r1 = 1.0 - abs(n1(u, R, 0.0) * 2.0 - 1.0);
		float r2 = 1.0 - abs(n1(u, R * 2.5, 0.13) * 2.0 - 1.0);
		float r3 = n1(u, R * 8.0, 0.29);
		return (r1 * 0.68 + r2 * 0.26 + r3 * 0.06) * (0.55 + 0.45 * big);
	} else if (style == 1) {   // 둥근 언덕
		return n1(u, R, 0.0) * 0.75 + n1(u, R * 2.5, 0.2) * 0.25;
	} else if (style == 2) {   // 도시: 칸마다 건물 높이
		float cells = R * 90.0;
		float id = floor(u * cells);
		float hh = textureLod(noise_tex, vec2(id * 0.137 + seed, 0.31), 0.0).r;
		hh = hh * hh * 1.4;
		float bigger = step(0.86, textureLod(noise_tex, vec2(id * 0.071 + seed, 0.77), 0.0).r);
		return hh * 0.6 + bigger * 0.55 + n1(u, R, 0.4) * 0.25;
	} else if (style == 4) {   // 탁자 바위: 꼭대기를 평평하게 자른 언덕
		float m = n1(u, R, 0.0) * 0.8 + n1(u, R * 4.0, 0.21) * 0.2;
		float tall = 0.45 + 0.55 * n1(u, R * 0.5 + 0.5, 0.37);
		return (smoothstep(0.42, 0.50, m) * 0.8 + m * 0.2) * tall;
	}
	// 떠 있는 섬: 덩어리 모양 (아래 경계는 따로)
	return n1(u, R, 0.0);
}

void fragment() {
	// 둘레 위치(0~1)와 높이(띠 아래 0 → 위 1)는 세상 좌표에서 (도형의 무늬 좌표에 기대지 않는다)
	float u = atan(wpos.x, wpos.z) / 6.2831853 + 0.5;
	float y = (wpos.y - band_bottom) / (band_top - band_bottom);
	float p = profile(u);
	float top = base_h + amp * p;
	float a = 1.0;
	if (style == 3) {
		// 섬: 일정 이상인 곳만, 위는 둥글고 아래는 뾰족하게 매달린 바위
		float isl = smoothstep(0.62, 0.68, p);
		float mid = base_h;
		float k = clamp((p - 0.62) / 0.3, 0.0, 1.0);   // 섬 가장자리 0 → 가운데 1
		float up = mid + amp * 0.10 * sqrt(k) + 0.002;
		float dn = mid - amp * pow(k, 0.7) * (0.75 + 0.25 * n1(u, repeat_count * 7.0, 0.5));
		if (isl <= 0.01 || y > up || y < dn) discard;
		a = 1.0;
		top = up;
	} else if (y > top) {
		discard;
	}
	// 위로 갈수록 진하고 아래(지평선 쪽)는 공기에 묻힌다
	float depth = clamp((top - y) / max(top, 0.01), 0.0, 1.0);
	vec3 c = color;
	// 해 쪽 비탈: 윤곽의 기울기로 밝기
	float slope = (profile(u + 0.002) - profile(u - 0.002)) * 40.0;
	vec2 out_dir = normalize(wpos.xz + vec2(1e-3));
	vec2 tangent = vec2(-out_dir.y, out_dir.x);
	float facing = -slope * dot(tangent, normalize(sun_dir.xz + vec2(1e-4))) * 0.5;
	c *= 1.0 + sun_side * clamp(facing, -1.0, 1.0);
	if (cap > 0.0 && style == 0) {
		// 산 높이의 cap 넘는 곳 + 높은 봉우리만 눈
		float frac = (y - base_h) / max(amp, 0.001);
		float snow = smoothstep(cap, cap + 0.05, frac + (n1(u, repeat_count * 20.0, 0.6) - 0.5) * 0.08);
		c = mix(c, cap_color, snow * 0.92);
	} else if (cap > 0.0 && style == 3) {
		// 떠 있는 섬: 윗면은 풀빛
		c = mix(c, cap_color, smoothstep(base_h - 0.004, base_h + 0.006, y) * cap);
	}
	c = mix(c, haze, clamp(haze_amt + depth * haze_amt * 0.6, 0.0, 1.0));
	ALBEDO = c;
}
