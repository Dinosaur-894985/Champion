shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
// 승천의 탑: 아래에서 차오르는 폭풍 구름바다 (SpireMotion). 가운데로 감겨 들어가며 돌고, 이따금 속에서 번개가 번쩍인다.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 deep : source_color = vec4(0.25, 0.25, 0.46, 1.0);
uniform vec4 mid : source_color = vec4(0.50, 0.50, 0.72, 1.0);
uniform vec4 crest : source_color = vec4(0.97, 0.92, 0.97, 1.0);
uniform vec4 bolt : source_color = vec4(0.62, 0.86, 1.0, 1.0);
uniform vec4 haze : source_color = vec4(0.93, 0.84, 0.90, 1.0);
uniform float anger = 0.0;       // 차오르는 동안 1
varying vec3 at;

float cloud(vec2 p) {
	float r = length(p);
	float a = 5.0 / (4.0 + r * 0.12) + TIME * 0.05;   // 가운데일수록 더 감긴다
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	float n = textureLod(noise_tex, q * 0.011 + TIME * 0.004, 0.0).r * 0.62;
	n += textureLod(noise_tex, q * 0.034 - TIME * 0.009, 0.0).r * 0.38;
	return n;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = 1.0 - smoothstep(60.0, 150.0, length(at.xz));
	VERTEX.y += (cloud(at.xz) - 0.5) * (8.0 + anger * 2.0) * near;
}

void fragment() {
	float n = cloud(at.xz);
	float n2 = cloud(at.xz + vec2(1.6, 1.1));
	float lit = clamp((n - n2) * 7.0 + 0.5, 0.0, 1.0);
	vec3 c = mix(deep.rgb, mid.rgb, smoothstep(0.22, 0.46, n));
	c = mix(c, crest.rgb, smoothstep(0.40, 0.70, n) * (0.45 + 0.55 * lit));
	// 구름 속 번개: 자리마다 다른 때에 짧게
	vec2 cell = floor(at.xz / 26.0);
	float h = fract(sin(dot(cell, vec2(12.9, 78.2))) * 4375.5);
	float t = fract(TIME * (0.16 + anger * 0.2) + h);
	float flash = step(t, 0.05) * (0.5 + 0.5 * sin(TIME * 90.0)) * smoothstep(0.62, 0.1, length(fract(at.xz / 26.0) - 0.5));
	c += bolt.rgb * flash * (1.0 - n) * 1.7;
	float far = smoothstep(90.0, 330.0, length(at.xz));
	ALBEDO = mix(c, haze.rgb, far) * 0.42;
	EMISSION = mix(c, haze.rgb, far) * 0.52 + bolt.rgb * anger * 0.05;
	ROUGHNESS = 1.0;
}
