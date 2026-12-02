shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 스킬 잔상: 몸 모양 그대로 멈춘 빛 껍데기. 가장자리가 밝고, 가는 가로줄이 흐른다 (되감기는 위로, 나머지는 아래로)

uniform vec4 tint : source_color = vec4(0.65, 0.55, 1.0, 1.0);
uniform float fade = 1.0;        // 1 → 0 으로 사라진다
uniform float lines = 0.0;       // 0 이면 줄 없음, 1 이면 테이프 줄무늬
uniform float flow = 1.0;        // 줄이 흐르는 쪽 (+ 위, - 아래)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fr = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	fr = fr * fr;
	float band = 1.0;
	if (lines > 0.0) {
		float s = fract(wpos.y * 9.0 - TIME * 3.0 * flow);
		band = mix(1.0, 0.35 + 1.1 * smoothstep(0.55, 0.9, s), lines);
	}
	// 밝은 경기장에서도 보이게 더하기가 아니라 섞기로 그린다 (가장자리는 하얗게 빛난다)
	float a = (0.14 + 1.1 * fr) * band * fade;
	ALBEDO = mix(tint.rgb, vec3(1.0), fr * 0.45);
	ALPHA = clamp(a, 0.0, 0.92);
}
