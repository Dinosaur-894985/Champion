// 얇은 외곽선: 화면 전체에 한 번 그려서 물체 가장자리(깊이가 확 바뀌는 곳)와
// 꺾인 모서리(면 방향이 확 바뀌는 곳)를 그 자리 색보다 조금 어둡게 칠한다.
// 검은 선이 아니라 '그 색의 진한 색'이라 만화처럼 튀지 않고 깔끔하게 모양이 살아난다.
// 먼 곳은 선을 흐리게 해서 지저분해지지 않게 한다. (Forward+ 전용: 웹에서는 안 쓴다)
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;

uniform float strength = 0.78;        // 선 진하기 (0 = 없음)
uniform float darken = 0.42;          // 선 색 = 그 자리 색 × 이 값
uniform vec3 ink = vec3(0.07, 0.08, 0.18);   // 모든 맵 공통 '먹' 색 (짙은 남색): 선 색에 조금 섞어 한 그림체로 보이게
uniform float ink_mix = 0.4;
uniform float width_px = 1.0;         // 1080 줄 화면 기준 선 굵기
uniform float depth_edge = 0.06;      // 깊이가 이 비율 넘게 바뀌면 가장자리
uniform float normal_edge = 0.55;     // 면 방향 차이가 이만큼 크면 모서리
uniform float fade_near = 26.0;       // 이 거리부터 흐려지기 시작
uniform float fade_far = 65.0;        // 이 거리면 선 없음

void vertex() {
	// 카메라와 상관없이 화면 전체를 덮는다
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 nrm(vec2 uv) {
	return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 px = width_px * max(VIEWPORT_SIZE.y / 1080.0, 1.0) / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float d0 = lin_depth(uv, INV_PROJECTION_MATRIX);
	float dl = lin_depth(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float dr = lin_depth(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float du = lin_depth(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float dd = lin_depth(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float near_d = min(d0, min(min(dl, dr), min(du, dd)));

	// 깊이: 2차 차이(가운데가 양옆보다 튀는 정도) → 비스듬한 바닥은 선이 안 생기고 물체 테두리만 생긴다
	float lap = abs(dl + dr - 2.0 * d0) + abs(du + dd - 2.0 * d0);
	float e_depth = smoothstep(depth_edge, depth_edge * 2.5, lap / max(near_d, 0.05));

	vec3 n0 = nrm(uv);
	float nd = (1.0 - dot(n0, nrm(uv + vec2(px.x, 0.0)))) + (1.0 - dot(n0, nrm(uv + vec2(0.0, px.y))));
	float e_norm = smoothstep(normal_edge, normal_edge * 1.8, nd);

	float edge = max(e_depth, e_norm * 0.8);
	edge *= 1.0 - smoothstep(fade_near, fade_far, near_d);
	vec3 scene = texture(screen_tex, uv).rgb;
	ALBEDO = mix(scene * darken, ink, ink_mix);
	ALPHA = clamp(edge * strength, 0.0, 1.0);
}
