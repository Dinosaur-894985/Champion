shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, shadows_disabled;
// 튀어 오르는 돌조각 (Vfx.Rocks). 포물선 → 한 번 튀고 → 바닥에 남았다가 작아지며 사라진다.
// 행렬 칸 = 속도 / (크기, 처음 각도, 도는 빠르기) / (수명, 늦게 나오는 시간, -) / 자리

uniform float age = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.45, 0.1);
const float G = 17.0;
varying flat vec3 tint;
varying flat float heat;

void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 s = MODEL_MATRIX[1].xyz;
	vec3 l = MODEL_MATRIX[2].xyz;
	vec3 pos = MODEL_MATRIX[3].xyz;
	float t = age - l.y;
	float k = t / max(l.x, 0.001);
	float t1 = 2.0 * vel.y / G;
	float a = clamp(t, 0.0, t1);
	float b = clamp(t - t1, 0.0, t1 * 0.35);
	float go = a + b * 0.5;
	pos += vec3(vel.x, 0.0, vel.z) * go;
	pos.y += vel.y * a - 0.5 * G * a * a + vel.y * 0.35 * b - 0.5 * G * b * b;
	float ang = s.y + s.z * go;
	vec3 ax = normalize(vec3(sin(s.y * 7.0), 0.4, cos(s.y * 5.0)));
	float c = cos(ang);
	float sn = sin(ang);
	vec3 v = VERTEX * c + cross(ax, VERTEX) * sn + ax * dot(ax, VERTEX) * (1.0 - c);
	float size = s.x * (1.0 - smoothstep(0.75, 1.0, k)) * step(0.0, t) * step(k, 1.0);
	size *= smoothstep(0.9, 2.6, -(VIEW_MATRIX * vec4(pos, 1.0)).z);   // 1인칭에서 눈앞을 가리지 않게
	VERTEX = (VIEW_MATRIX * vec4(pos + v * size, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	tint = COLOR.rgb;
	heat = exp(-max(t, 0.0) * 3.0) * COLOR.a;
}

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	ALBEDO = tint;
	ROUGHNESS = 0.95;
	EMISSION = hot * heat;
}
