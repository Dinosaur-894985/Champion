// 이펙트 셰이더가 같이 쓰는 잡음 함수와 달아오른 색

float fx_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 fx_hash2(vec2 p) {
	return vec2(fx_hash(p), fx_hash(p + 47.31));
}

float fx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(fx_hash(i), fx_hash(i + vec2(1.0, 0.0)), f.x),
			mix(fx_hash(i + vec2(0.0, 1.0)), fx_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fx_fbm(vec2 p) {
	return fx_noise(p) * 0.55 + fx_noise(p * 2.1 + 7.7) * 0.3 + fx_noise(p * 4.3 + 3.1) * 0.15;
}

// 보로노이 칸 경계까지의 거리 비슷한 값 (0 = 경계): 갈라진 바닥 무늬
float fx_cracks(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + fx_hash2(i + g) * 0.9 - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}

// 옆으로 돌아 이어지는 잡음 (u: 0~1 한 바퀴, n: 한 바퀴에 몇 칸). 원통·원판에서 이음매가 안 보이게
float fx_wrap(float u, float v, float n) {
	u = fract(u);
	return mix(fx_noise(vec2(u * n, v)), fx_noise(vec2((u - 1.0) * n, v)), u);
}

// 불꽃 색(금색·주황)이면 1, 다른 색이면 0
float fx_warm(vec3 tint) {
	return smoothstep(0.25, 0.6, min(tint.r - tint.b, (tint.g - tint.b) * 3.0));
}

// 뜨거운 정도(0~1) → 색. 금색·주황 계열은 불: 검붉은색 → 주황 → tint → 하얀빛
// 다른 색(파랑·보라·초록·진홍)은 그 색 안에서: 짙은 색 → 진한 색 → tint → 거의 하얀빛
vec3 fx_heat(float h, vec3 tint) {
	// 웹(색처리 방식이 다름)은 같은 색이 훨씬 붉고 어둡게 나와서 조금 밝은 주황으로
	float warm = fx_warm(tint);
	vec3 pure = tint * tint * vec3(0.95);
	vec3 low = mix(pure * 0.75, OUTPUT_IS_SRGB ? vec3(0.22, 0.03, 0.006) : vec3(0.09, 0.010, 0.003), warm);
	vec3 mid = mix(pure * 0.92, OUTPUT_IS_SRGB ? vec3(1.0, 0.24, 0.03) : vec3(0.90, 0.13, 0.012), warm);
	vec3 top = mix(mix(tint, vec3(1.0), 0.82), vec3(1.0, 0.95, 0.82), warm);
	vec3 c = mix(low, mid, smoothstep(0.0, 0.40, h));
	c = mix(c, tint, smoothstep(0.36, 0.76, h));
	return mix(c, top, smoothstep(0.84, 1.05, h));
}
