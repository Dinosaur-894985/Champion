shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 충격으로 공기가 일그러지는 고리 (화면을 보는 판). 앱의 '보통' 화질부터만 쓴다: 화면을 한 번 더 읽는다
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float k = 0.0;      // 0 → 1 퍼진 정도
uniform float strength = 0.035;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
			INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float ring = smoothstep(k * 0.92 - 0.30, k * 0.92 - 0.06, r) * (1.0 - smoothstep(k * 0.92 - 0.06, k * 0.92 + 0.06, r));
	ring *= (1.0 - k) * (1.0 - smoothstep(0.92, 1.0, r));
	vec2 off = (r > 0.001 ? d / r : vec2(0.0)) * vec2(1.0, -1.0) * ring * strength;
	ALBEDO = textureLod(screen, SCREEN_UV - off, 0.0).rgb * (1.0 + ring * 0.12);
	ALPHA = smoothstep(0.0, 0.06, ring);
}
