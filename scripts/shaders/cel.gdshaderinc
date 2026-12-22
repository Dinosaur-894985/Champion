// 우리 그림체 (캐릭터 공통)
// - 부드러운 셀 명암: 빛 받는 쪽과 그늘 쪽이 부드러운 띠 하나로 나뉜다 (Godot 툰 명암: 거칠기 = 띠의 부드러움).
//   둥근 몸에서는 애니·히어로 게임 같은 깔끔한 명암이 된다. 맵(각진 건물)은 면마다 밝기가 달라야 입체감이 살아서 원래 명암을 쓴다.
// - 테두리 빛: 몸 가장자리에 하늘빛 테두리를 더해 어떤 맵에서도 실루엣이 또렷하다.
// 조명 방향과 상관없이 늘 같은 양이라 맵마다 캐릭터가 같은 그림체로 보인다 (RenderStyle.EDGE_* 와 같은 값).
vec3 cel_edge(vec3 n, vec3 v, vec3 albedo) {
	float f = pow(1.0 - clamp(dot(normalize(n), normalize(v)), 0.0, 1.0), 2.5);
	return (albedo * 0.7 + vec3(0.80, 0.88, 1.0) * 0.16) * f * 0.8;
}

const float CEL_SOFT = 0.45;   // 그늘 띠 부드러움 (0.2 또렷 ~ 0.6 흐릿)

// 툰 명암에 넘길 거칠기: 금속이 아니면 띠 부드러움, 금속은 원래 값 (반짝임 모양 유지)
float cel_rough(float rough, float metal) {
	return mix(CEL_SOFT, rough, step(0.5, metal));
}
