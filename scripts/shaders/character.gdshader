shader_type spatial;
// 결투사 몸 (Quaternius 모델) 재질: 그림 한 장 + 피부색 + 옷 물들이기 + 테두리 빛
// dye_mode 0: 그대로, 1: 초록 천(레인저 옷)을 물들임, 2: 밝은 천(평민 옷)을 물들임, 3: 피부(곱하기)
render_mode cull_back, diffuse_toon, specular_schlick_ggx;
#include "res://scripts/shaders/cel.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_color = vec4(1.0);
uniform int dye_mode = 0;
// 색은 스크립트가 선형 색으로 바꿔 넣는다 (웹용 호환 렌더러는 source_color 색을 바꿔 주지 않아 너무 밝아진다)
uniform vec4 dye = vec4(1.0);
// 물들이지 않는 곳(가죽 등)을 함께 어둡게/밝게
uniform float shade = 1.0;
uniform float rough = 0.78;
uniform float rim_amt = 0.28;
// 웹용 호환 렌더러(OpenGL)는 그림을 sRGB 그대로 다룬다 (SkinModel 이 정해 준다)
uniform bool gamma_space = false;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 lin2srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 srgb2lin(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * base_color.rgb;
	// 색 계산은 사람 눈 기준(sRGB)으로 한다. 웹용 호환 렌더러는 그림을 이미 sRGB 로 다룬다
	vec3 cs = gamma_space ? c : lin2srgb(c);
	vec3 ds = lin2srgb(dye.rgb);
	if (dye_mode == 3) {
		cs *= ds;
	} else if (dye_mode > 0) {
		vec3 hsv = rgb2hsv(cs);
		float mask;
		float ref;
		if (dye_mode == 1) {
			float dh = abs(hsv.x - 0.33);
			mask = (1.0 - smoothstep(0.07, 0.13, dh)) * smoothstep(0.12, 0.3, hsv.y);
			ref = 0.42;
		} else {
			mask = smoothstep(0.5, 0.62, hsv.z) * (1.0 - smoothstep(0.3, 0.42, hsv.y));
			ref = 0.78;
		}
		// 물감 색에 원래 그림의 밝고 어두움(주름, 그늘)을 곱한다. ref = 그 천의 보통 밝기
		vec3 dyed = ds * clamp(luma(cs) / ref, 0.0, 1.5);
		cs = mix(cs * shade, dyed, mask);
	}
	ALBEDO = gamma_space ? cs : srgb2lin(cs);
	EMISSION = cel_edge(NORMAL, VIEW, ALBEDO);
	ROUGHNESS = cel_rough(rough, 0.0);
	SPECULAR = 0.12;   // 툰 명암에선 천이 번들거리지 않게 낮춘다
	RIM = rim_amt;
	RIM_TINT = 0.6;
}
