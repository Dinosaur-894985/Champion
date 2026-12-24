shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// 연기·불꽃·불티 여러 장을 한 번에 그린다 (Vfx.Sprites). 움직임은 모두 여기서 계산해 CPU 를 쓰지 않는다.
// 조각마다: 행렬 칸 = 속도 / (처음 크기, 끝 크기, 각도) / (수명, 늦게 나오는 시간, 도는 빠르기) / 자리
//           INSTANCE_CUSTOM = (그림 번호 + 종류*16, 늘어남, 중력, 공기 저항),  COLOR = 색 + 밝기
// 미리 곱한 섞기라서 빛나는 것(더하기)과 연기(덮기)를 순서대로 한 번에 그릴 수 있다.
#include "fx_noise.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform float age = 0.0;
uniform float loop = 0.0;        // 1 이면 끝난 조각이 다시 나온다 (모으는 동안)
uniform float amount = 1.0;      // 전체 진하기
uniform float ground = -1000.0;  // 바닥 높이: 연기가 바닥과 만나는 곳을 부드럽게 지운다
uniform vec3 shift = vec3(0.0);  // 따라다니는 자리
uniform float cutoff = 1.0e6;    // 이 시각 뒤에 나올 조각은 나오지 않는다 (날아가던 것이 벽에 막혔을 때)

const int GLOW = 0;
const int SMOKE = 1;
const int FIRE = 2;
const int JET = 3;       // 바닥에서 위로 솟는 불기둥
const int FLAT = 4;      // 바닥에 눕는 먼지 고리

varying flat vec4 info;     // 지난 비율, 종류, 밝기, 카메라와 가까워 지우는 정도
varying flat vec3 tint;
varying flat vec2 cell;
varying flat vec2 light_uv; // 그림 안에서 위(빛)가 있는 쪽
varying float wy;

void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 s = MODEL_MATRIX[1].xyz;
	vec3 l = MODEL_MATRIX[2].xyz;
	vec3 pos = MODEL_MATRIX[3].xyz + shift;
	int code = int(INSTANCE_CUSTOM.x + 0.5);
	int kind = code / 16;
	int t_i = code - kind * 16;
	float t = loop > 0.5 ? mod(age + l.y, l.x) : age - l.y;
	float k = t / max(l.x, 0.001);
	bool show = k >= 0.0 && k < 1.0 && l.y <= cutoff && (loop < 0.5 || age + 0.001 >= t);
	float drag = INSTANCE_CUSTOM.w;
	float slow = exp(-drag * max(t, 0.0));
	float go = drag > 0.01 ? (1.0 - slow) / drag : t;
	pos += vel * go + vec3(0.0, -0.5 * INSTANCE_CUSTOM.z * t * t, 0.0);
	float grow = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k);
	float size = mix(s.x, s.y, kind == GLOW ? k : grow);
	float rot = s.z + l.z * go;
	vec2 q = UV * 2.0 - 1.0;
	q.y = -q.y;
	mat2 r = mat2(vec2(cos(rot), sin(rot)), vec2(-sin(rot), cos(rot)));
	vec4 vp = VIEW_MATRIX * vec4(pos, 1.0);
	light_uv = vec2(sin(rot), -cos(rot));
	wy = pos.y;
	if (kind == FLAT) {
		vec2 g = r * q * size;
		vp = VIEW_MATRIX * vec4(pos + vec3(g.x, 0.0, g.y), 1.0);
		light_uv = vec2(0.0, -1.0);
	} else if (kind == JET) {
		// 밑동은 바닥에 붙이고 위로 길게. 늘어남 = 높이 배수
		vec3 side = normalize(vec3(VIEW_MATRIX[0].x, 0.0, VIEW_MATRIX[2].x) + vec3(0.0001, 0.0, 0.0));
		float h = size * INSTANCE_CUSTOM.y * (0.55 + 0.45 * grow);
		vec3 w = pos + side * q.x * size + vec3(sin(rot) * 0.13, 1.0, cos(rot) * 0.13) * (q.y + 0.86) * h;
		vp = VIEW_MATRIX * vec4(w, 1.0);
		wy = w.y + 0.2;
	} else if (INSTANCE_CUSTOM.y > 0.001) {
		// 날아가는 쪽으로 길쭉한 불티
		vec3 v = (VIEW_MATRIX * vec4(vel * slow + vec3(0.0, -INSTANCE_CUSTOM.z * t, 0.0), 0.0)).xyz;
		// 화면에서 보이는 방향: 나에게 다가오는 것은 가운데에서 바깥으로 뻗는다
		vec2 seen = v.xy + vp.xy * v.z / max(-vp.z, 0.5);
		float run = length(seen);
		vec2 ax = run > 0.001 ? seen / run : vec2(0.0, 1.0);
		vp.xy += ax * q.y * size * (1.0 + INSTANCE_CUSTOM.y * min(run, length(v))) + vec2(ax.y, -ax.x) * q.x * size;
	} else {
		vec2 o = r * q * size;
		vp.xy += o;
		wy = pos.y + (INV_VIEW_MATRIX * vec4(o, 0.0, 0.0)).y;
	}
	if (!show) {
		vp = vec4(0.0, 0.0, 10.0, 1.0);
	}
	VERTEX = vp.xyz;
	info = vec4(clamp(k, 0.0, 1.0), float(kind), COLOR.a, smoothstep(0.7, 2.4, -(VIEW_MATRIX * vec4(pos, 1.0)).z));
	tint = COLOR.rgb;
	cell = vec2(float(t_i % 4), float(t_i / 4));
}

float mask(vec2 uv, vec2 c) {
	return texture(atlas, (c + clamp(uv, 0.01, 0.99)) * 0.25).r;
}

void fragment() {
	float k = info.x;
	int kind = int(info.y + 0.5);
	float m = mask(UV, cell);
	vec3 col;
	float a;
	if (kind == GLOW) {
		float f = (1.0 - k * k) * amount;
		// 밝은 경기장에서도 보이게 조금 덮으면서 빛난다
		a = m * f * 0.55;
		col = mix(tint, mix(tint * 0.2 + 0.8, vec3(1.0, 0.95, 0.85), fx_warm(tint)), m * m * 0.45) * m * f * info.z;
	} else if (kind == FIRE || kind == JET) {
		// 그림을 가장자리부터 갉아 먹으며 식는다: 하얀빛 → 금빛 → 주황 → 검붉게
		float n = fx_noise(UV * 5.0 + cell * 3.7 + vec2(0.0, k * 3.0));
		float left = 1.0 - k;
		float v = m * (0.72 + 0.56 * n) - k * (kind == JET ? 1.0 : 0.55);
		a = smoothstep(0.02, 0.30, v) * smoothstep(0.0, 0.25, left);
		float h = clamp(v * (0.45 + 0.95 * left), 0.0, 1.0);
		col = fx_heat(h, tint) * (0.6 + 1.7 * h * h) * info.z * a;
		a *= mix(0.55, 0.9, 1.0 - h);
		float soft = amount * smoothstep(-0.02, 0.22, wy - ground);   // 바닥에 칼로 자른 듯 잘리지 않게
		a *= soft;
		col *= soft;
	} else {
		// 연기·먼지: 위쪽은 햇빛을 받고 아래쪽은 그늘진다. 얇은 곳부터 흩어진다
		float up = mask(UV + light_uv * 0.07, cell);
		float shade = clamp(0.62 + (m - up) * 1.5, 0.0, 1.0);
		float er = k * k * 0.85;
		a = smoothstep(er, er + 0.42, m) * smoothstep(0.0, 0.06, k) * (1.0 - k * k);
		a *= info.z * amount * info.w;
		if (kind == SMOKE) {
			a *= smoothstep(-0.05, 0.4, wy - ground);
		}
		// 웹은 어두운 색이 거의 검게 가라앉아서 조금 밝힌다
		col = (OUTPUT_IS_SRGB ? pow(tint, vec3(0.72)) : tint) * mix(0.42, 1.12, shade);
		col += vec3(1.0, 0.42, 0.10) * smoothstep(0.1, 0.3, tint.r - tint.b) * exp(-k * 14.0) * m * 0.9;   // 막 터졌을 때 안쪽이 달아오른다
		col *= a;
	}
	if (kind == GLOW || kind == FIRE || kind == JET) {
		float near = mix(kind == GLOW ? 0.22 : 0.0, 1.0, info.w);
		col *= near;
		a *= near;
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
