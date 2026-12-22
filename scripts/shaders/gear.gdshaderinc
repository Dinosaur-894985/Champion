// 우리만의 옷(OutfitGear) 공통 재질. 무늬는 옷을 만든 기준 자세(T 자세)의 자리로 그려서 움직여도 미끄러지지 않는다.
// UV = 기준 자리 (x, y), UV2 = (기준 자리 z, 가장자리까지 거리 m). 색은 스크립트가 선형 색으로 넣는다.
render_mode diffuse_toon, specular_schlick_ggx;
#include "res://scripts/shaders/cel.gdshaderinc"

uniform vec4 base_col = vec4(0.5);
uniform vec4 trim_col = vec4(0.8, 0.6, 0.2, 1.0);
uniform vec4 glow_col = vec4(0.0);      // a = 세기 (0 이면 빛 없음)
uniform float trim_w = 0.0;             // 가장자리 테두리 폭 (m)
uniform float trim_metal = 0.0;
uniform float trim_rough = 0.4;
uniform float metal = 0.0;
uniform float rough = 0.7;
uniform int pattern = 0;                // 0 천, 1 판(홈), 2 감개 띠, 3 매끈
uniform vec3 groove_dir = vec3(0.0, 1.0, 0.0);
uniform float groove_step = 0.0;        // 0 이면 홈 없음
uniform float groove_off = 0.0;
uniform float groove_w = 0.004;
uniform bool groove_glow = false;       // 홈이 빛난다 (기갑)
uniform bool mirror_x = true;           // 왼쪽·오른쪽 같은 무늬
uniform float rim_amt = 0.22;
uniform bool gamma_space = false;
uniform bool inner_dark = false;        // 천 안쪽 면은 어둡게 (망토)
uniform float grow = 0.0;               // 겉으로 부풀리기 (1인칭 팔: 눈앞에서 맨살이 옷을 뚫고 나오지 않게)

varying vec3 rp;
varying float edge;

vec3 lin2srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	VERTEX += NORMAL * grow;
	rp = vec3(UV.x, UV.y, UV2.x);
	edge = UV2.y;
}

void fragment() {
	vec3 p = rp;
	if (mirror_x) {
		p.x = abs(p.x);
	}
	vec3 col = base_col.rgb;
	float m = metal;
	float r = rough;
	vec3 emit = vec3(0.0);
	// 바탕 결: 천은 잔 올, 판은 아주 옅은 얼룩
	float n = vnoise(p * 60.0);
	if (pattern == 0) {
		float weave = sin(p.y * 900.0) * sin((p.x + p.z) * 900.0);
		col *= 0.93 + 0.07 * n + 0.025 * weave;
	} else if (pattern == 2) {
		// 감개: 비스듬히 겹쳐 감은 띠. 띠마다 위는 밝고 아래 겹친 곳은 어둡다
		float s = groove_step > 0.0 ? groove_step : 0.03;
		float d = dot(p, normalize(groove_dir)) + (p.x + p.z) * 0.35;
		float f = fract((d - groove_off) / s);
		col *= mix(0.68, 1.04, smoothstep(0.0, 0.35, f)) * (0.95 + 0.05 * n);
	} else {
		col *= 0.96 + 0.04 * n;
	}
	// 홈 (판 나눔선)
	if (groove_step > 0.0 && pattern != 2) {
		float d = dot(p, normalize(groove_dir)) - groove_off;
		float g = abs(fract(d / groove_step + 0.5) - 0.5) * groove_step;
		float line = 1.0 - smoothstep(groove_w * 0.5, groove_w, g);
		if (groove_glow) {
			emit += glow_col.rgb * glow_col.a * line;
			col = mix(col, glow_col.rgb, line * 0.7);
		} else {
			// 홈 안은 어둡고, 바로 옆 턱은 살짝 밝다
			float lip = (1.0 - smoothstep(groove_w, groove_w * 2.2, g)) - line;
			col *= 1.0 - 0.55 * line + 0.12 * lip;
		}
	}
	// 가장자리 테두리 (금장, 빛 띠 등) + 테두리 안쪽의 얇은 그늘
	if (trim_w > 0.0) {
		float t = 1.0 - smoothstep(trim_w * 0.85, trim_w, edge);
		float shadow = (1.0 - smoothstep(trim_w, trim_w * 1.6, edge)) * (1.0 - t);
		col *= 1.0 - 0.25 * shadow;
		col = mix(col, trim_col.rgb * (0.94 + 0.08 * n), t);
		m = mix(m, trim_metal, t);
		r = mix(r, trim_rough, t);
		if (glow_col.a > 0.0 && !groove_glow) {
			emit += glow_col.rgb * glow_col.a * t;
		}
	}
	if (inner_dark && !FRONT_FACING) {
		col *= 0.55;
	}
	ALBEDO = gamma_space ? lin2srgb(col) : col;
	EMISSION = (gamma_space ? lin2srgb(emit) : emit) + cel_edge(NORMAL, VIEW, ALBEDO);
	METALLIC = m;
	ROUGHNESS = cel_rough(r, m);
	SPECULAR = mix(0.12, 0.45, m);
	RIM = rim_amt;
	RIM_TINT = 0.6;
}
