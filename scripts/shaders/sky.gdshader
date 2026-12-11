shader_type sky;
// 하늘: 위(top) → 지평선(horizon) 색 띠, 아래는 땅 색. 해 원반과 둘레 빛, 구름 두 층.
// - 낮은 뭉게구름: 미리 만든 무늬(cloud_tex)를 비틀어 읽고, 해 쪽으로 한 번 더 읽어
//   '해를 가리는 쪽이 짙으면 그늘'로 밑면은 어둡게, 해 쪽 가장자리는 은빛으로.
// - 높은 새털구름: 같은 무늬를 길게 늘여 옅은 결로.
// - 지평선 가까이 옅은 안개 띠, 해 쪽 하늘은 조금 따뜻하게.
// TIME 을 안 써서 주변 빛(반사) 계산은 한 번만 한다.

uniform vec3 top_color : source_color = vec3(0.3, 0.58, 0.9);
uniform vec3 horizon_color : source_color = vec3(0.86, 0.9, 0.93);
uniform vec3 ground_horizon : source_color = vec3(0.8, 0.82, 0.78);
uniform vec3 ground_color : source_color = vec3(0.45, 0.52, 0.4);
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.45;
uniform vec3 cloud_color : source_color = vec3(1.0, 0.99, 0.97);
uniform vec3 cloud_shade : source_color = vec3(0.78, 0.82, 0.92);
uniform float sun_glow = 0.45;
uniform float cirrus = 0.35;     // 높은 새털구름 양 (0 이면 없음)

float cloud_shape(vec2 uv) {
	// 무늬로 무늬를 비틀어 둥근 덩어리가 덜 반복돼 보이게
	vec2 w = vec2(texture(cloud_tex, uv * 0.37 + vec2(0.13, 0.71)).r, texture(cloud_tex, uv * 0.37 + vec2(0.59, 0.23)).r) - 0.5;
	vec2 p = uv + w * 0.22;
	float n = texture(cloud_tex, p).r;
	float n2 = texture(cloud_tex, p * 2.3 + vec2(0.37, 0.11)).r;
	float n3 = texture(cloud_tex, p * 5.1 + vec2(0.83, 0.47)).r;
	return n * 0.66 + n2 * 0.24 + n3 * 0.10;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float sd = max(dot(d, sun_dir), 0.0);
	vec3 col;
	if (h >= 0.0) {
		float t = pow(clamp(h / 0.55, 0.0, 1.0), 0.65);
		col = mix(horizon_color, top_color, t);
		// 해 쪽 하늘은 지평선 빛이 더 높이 올라온다
		col = mix(col, horizon_color * 1.04, pow(sd, 3.0) * 0.35 * (1.0 - t));

		// 높은 새털구름 (뭉게구름 뒤에, 아주 옅게)
		if (cirrus > 0.0) {
			vec2 cu = d.xz / (h + 0.08) * 0.05;
			vec2 st = vec2(cu.x * 0.45 + cu.y * 0.2, cu.y * 3.2 - cu.x * 0.6);
			float ci = texture(cloud_tex, st + vec2(0.21, 0.67)).r * 0.7 + texture(cloud_tex, st * 2.7).r * 0.3;
			float cm = smoothstep(0.52, 0.78, ci) * smoothstep(0.03, 0.3, h) * cirrus;
			col = mix(col, mix(cloud_color, horizon_color, 0.25), cm * 0.55);
		}

		// 낮은 뭉게구름: 높이에 따라 펼친 평면 좌표
		vec2 uv = d.xz / (h + 0.18) * 0.22;
		float shape = cloud_shape(uv);
		float lo = 1.0 - cloud_cover;
		float c = smoothstep(lo, lo + 0.16, shape);
		c *= smoothstep(0.015, 0.18, h);   // 지평선 근처에선 흐려진다
		if (c > 0.001) {
			// 해 쪽으로 조금 옮겨 한 번 더: 그쪽이 더 짙으면 해를 가려 그늘
			vec2 toward = normalize(sun_dir.xz + vec2(1e-4)) * 0.035;
			float ahead = cloud_shape(uv + toward);
			float shadow = clamp((ahead - shape) * 5.0 + 0.5, 0.0, 1.0);
			float dense = smoothstep(lo, lo + 0.45, shape);
			float lit = clamp(1.0 - shadow * 0.75 - dense * 0.25, 0.0, 1.0);
			vec3 cc = mix(cloud_shade, cloud_color, lit);
			// 해를 등진 얇은 가장자리는 은빛으로 빛난다
			float edge = (1.0 - smoothstep(lo, lo + 0.1, shape)) * pow(sd, 6.0);
			cc += LIGHT0_ENABLED ? LIGHT0_COLOR * edge * 0.6 : vec3(0.0);
			// 멀리 있는 구름은 하늘색에 묻힌다
			cc = mix(cc, horizon_color, (1.0 - smoothstep(0.02, 0.35, h)) * 0.45);
			col = mix(col, cc, c * 0.94);
		}
		// 지평선 안개 띠
		col = mix(col, horizon_color * 1.03, (1.0 - smoothstep(0.0, 0.06, h)) * 0.5);
	} else {
		col = mix(ground_horizon, ground_color, smoothstep(0.0, 0.3, -h));
	}
	if (LIGHT0_ENABLED) {
		vec3 sun = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += sun * (pow(sd, 48.0) * sun_glow + pow(sd, 6.0) * 0.12);
		if (!AT_CUBEMAP_PASS) {
			float disk = smoothstep(0.9992, 0.9996, sd);
			col += sun * disk * 6.0;
		}
	}
	COLOR = col;
}
