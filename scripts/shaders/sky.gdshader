shader_type sky;
// 하늘: 위(top) → 지평선(horizon) 색 띠, 아래는 땅 색. 해 원반과 둘레 빛, 구름.
// 구름은 미리 만든 무늬(cloud_tex)를 하늘 평면에 펼쳐 읽기만 한다 (매 화면 계산이 가볍다).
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

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		float t = pow(clamp(h / 0.55, 0.0, 1.0), 0.65);
		col = mix(horizon_color, top_color, t);
		// 구름: 높이에 따라 펼친 평면 좌표
		vec2 uv = d.xz / (h + 0.18) * 0.22;
		float n = texture(cloud_tex, uv).r;
		float n2 = texture(cloud_tex, uv * 2.3 + vec2(0.37, 0.11)).r;
		float shape = n * 0.75 + n2 * 0.25;
		float lo = 1.0 - cloud_cover;
		float c = smoothstep(lo, lo + 0.18, shape);
		c *= smoothstep(0.015, 0.18, h);   // 지평선 근처에선 흐려진다
		float lit = 0.5;
		if (LIGHT0_ENABLED) {
			lit = clamp(dot(d, LIGHT0_DIRECTION) * 0.5 + 0.5, 0.0, 1.0);
		}
		// 구름 아래쪽(무늬가 옅은 가장자리)은 그늘, 해 쪽은 밝게
		vec3 cc = mix(cloud_shade, cloud_color, clamp(smoothstep(lo, lo + 0.4, shape) * 0.7 + lit * 0.4, 0.0, 1.0));
		col = mix(col, cc, c * 0.92);
	} else {
		col = mix(ground_horizon, ground_color, smoothstep(0.0, 0.3, -h));
	}
	if (LIGHT0_ENABLED) {
		float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
		vec3 sun = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += sun * (pow(sd, 48.0) * sun_glow + pow(sd, 6.0) * 0.12);
		if (!AT_CUBEMAP_PASS) {
			float disk = smoothstep(0.9992, 0.9996, sd);
			col += sun * disk * 6.0;
		}
	}
	COLOR = col;
}
