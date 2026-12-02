shader_type canvas_item;
// 1인칭 화면 효과 (스킬). 값이 모두 0 이면 부르는 쪽이 이 화면을 숨긴다.
//   rewind : 되감기 — 색이 바래고 보랏빛, 화면이 가로로 찢어지듯 흔들리고, 줄무늬가 위로 감기고, 가운데 시계 눈금이 거꾸로 돈다
//   slow   : 시간 감속을 당함 — 푸르게 가라앉고 가장자리가 얼어붙는 듯
//   mark   : 표식이 붙음 — 가장자리가 붉게 맥박친다
//   cloak  : 분신으로 투명 — 가장자리가 물결처럼 일렁이고 차가운 빛
//   sprint : 질주 모드 — 가장자리에 금빛 속도선
//   blink  : 점멸 — 순간 가운데로 빨려드는 번짐

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float rewind = 0.0;
uniform float slow = 0.0;
uniform float mark = 0.0;
uniform float cloak = 0.0;
uniform float sprint = 0.0;
uniform float blink = 0.0;
uniform float haste = 0.0;   // 질풍: 초록 바람 줄
uniform float iron = 0.0;    // 철벽: 금빛 테두리가 단단히 감싼다
uniform float spin = 0.0;
uniform vec4 c_rewind : source_color = vec4(0.65, 0.55, 1.0, 1.0);
uniform vec4 c_slow : source_color = vec4(0.45, 0.7, 1.0, 1.0);
uniform vec4 c_mark : source_color = vec4(1.0, 0.3, 0.25, 1.0);
uniform vec4 c_cloak : source_color = vec4(0.75, 0.9, 1.0, 1.0);
uniform vec4 c_sprint : source_color = vec4(1.0, 0.72, 0.25, 1.0);

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 c = (uv - 0.5) * vec2(aspect, 1.0);
	float r = length(c);
	float edge = smoothstep(0.35, 0.95, r);

	// --- 화면을 비트는 것들 ---
	vec2 suv = uv;
	if (rewind > 0.0) {
		// 테이프가 거꾸로 감기듯: 굵은 가로 띠가 위로 흐르며 옆으로 밀린다
		float band = floor(uv.y * 18.0 + TIME * 14.0);
		float jit = (hash(band + floor(TIME * 24.0)) - 0.5) * 0.03 * rewind;
		suv.x += jit * step(0.72, hash(band * 1.7));
		suv.x += sin(uv.y * 40.0 + TIME * 30.0) * 0.0025 * rewind;
	}
	if (cloak > 0.0) {
		suv += vec2(sin(uv.y * 30.0 + TIME * 6.0), cos(uv.x * 26.0 + TIME * 5.0)) * 0.004 * cloak * edge;
	}
	if (blink > 0.0) {
		suv = mix(suv, vec2(0.5), 0.06 * blink * r);
	}
	// 색 갈라짐 (되감기, 점멸)
	float split = 0.006 * rewind + 0.005 * blink;
	vec2 dir = normalize(c + vec2(0.0001)) * split * (0.4 + r);
	vec3 col;
	col.r = textureLod(screen, suv + dir, 0.0).r;
	col.g = textureLod(screen, suv, 0.0).g;
	col.b = textureLod(screen, suv - dir, 0.0).b;

	// --- 색 ---
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	if (rewind > 0.0) {
		vec3 tape = mix(vec3(lum), c_rewind.rgb * (lum * 1.25 + 0.06), 0.55);
		col = mix(col, tape, rewind * 0.85);
		// 위로 감기는 가는 줄무늬
		float sl = fract(uv.y * 160.0 + TIME * 22.0);
		col *= 1.0 - 0.12 * rewind * smoothstep(0.5, 1.0, sl);
		// 가운데 시계 눈금이 거꾸로 돈다
		float ang = atan(c.y, c.x) + spin;
		float step_a = 6.2831853 / 12.0;
		float arc = abs(ang - floor(ang / step_a + 0.5) * step_a) * r;
		float ring = (1.0 - smoothstep(0.003, 0.006, abs(r - 0.36))) * 0.5;
		float ticks = (1.0 - smoothstep(0.004, 0.008, arc)) * step(0.33, r) * step(r, 0.36);
		col += c_rewind.rgb * (ring + ticks) * 0.55 * rewind;
		col += c_rewind.rgb * edge * 0.35 * rewind;
	}
	if (slow > 0.0) {
		col = mix(col, mix(vec3(lum), c_slow.rgb * (lum + 0.08), 0.5), slow * 0.5);
		float frost = edge * (0.65 + 0.35 * sin(atan(c.y, c.x) * 14.0 + r * 30.0));
		col += c_slow.rgb * frost * 0.32 * slow;
	}
	if (mark > 0.0) {
		float pulse = 0.55 + 0.45 * sin(TIME * 7.0);
		col += c_mark.rgb * smoothstep(0.45, 1.0, r) * 0.38 * mark * pulse;
	}
	if (cloak > 0.0) {
		col = mix(col, col * vec3(0.85, 0.95, 1.08), cloak * 0.6);
		col += c_cloak.rgb * edge * 0.18 * cloak;
	}
	if (sprint > 0.0) {
		// 가장자리에서 바깥으로 흐르는 속도선
		float ang = atan(c.y, c.x);
		float lane = floor(ang * 34.0);
		float seed = hash(lane);
		float streak = smoothstep(0.92, 1.0, sin(ang * 34.0 * 3.14159) * 0.5 + 0.5);
		float run = fract(r * 2.2 - TIME * (2.5 + seed * 2.0) + seed);
		float lines = streak * smoothstep(0.6, 1.0, run) * step(0.45, seed);
		col += c_sprint.rgb * lines * smoothstep(0.42, 0.85, r) * 0.6 * sprint;
		col += c_sprint.rgb * smoothstep(0.55, 1.1, r) * 0.12 * sprint;
	}
	if (blink > 0.0) {
		// 순간 앞으로: 가운데로 모여드는 하얀 빛줄기 + 푸른 테두리
		float ang = atan(c.y, c.x);
		float seed = hash(floor(ang * 48.0));
		float streak = smoothstep(0.8, 1.0, sin(ang * 48.0 * 3.14159) * 0.5 + 0.5) * step(0.35, seed);
		float run = smoothstep(0.15 + seed * 0.2, 0.9, r);
		col += mix(vec3(0.6, 0.75, 1.0), vec3(1.0), 0.5) * streak * run * 0.5 * blink;
		col += vec3(0.6, 0.75, 1.0) * smoothstep(0.45, 1.1, r) * 0.3 * blink;
	}
	if (haste > 0.0) {
		float ang = atan(c.y, c.x);
		float seed = hash(floor(ang * 26.0) + 7.0);
		float streak = smoothstep(0.9, 1.0, sin(ang * 26.0 * 3.14159) * 0.5 + 0.5) * step(0.5, seed);
		float run = fract(r * 1.8 - TIME * (2.0 + seed * 1.5) + seed);
		col += vec3(0.55, 1.0, 0.7) * streak * smoothstep(0.6, 1.0, run) * smoothstep(0.45, 0.9, r) * 0.5 * haste;
	}
	if (iron > 0.0) {
		float bx = max(abs(uv.x - 0.5), abs(uv.y - 0.5)) * 2.0;
		col += vec3(1.0, 0.85, 0.4) * smoothstep(0.82, 1.0, bx) * (0.45 + 0.15 * sin(TIME * 12.0)) * iron;
	}
	COLOR = vec4(col, 1.0);
}
