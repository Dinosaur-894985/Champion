class_name Credits
## 만든 사람과 사용 허가(라이선스) 글.
## 설정 → '정보' 칸에서 보이고, Windows 빌드 때 CREDITS.txt 로도 써서 zip 에 함께 넣는다
## (tools/write_credits.gd). 글꼴(SIL OFL)과 Godot(MIT) 은 "배포할 때 허가 글을 같이 넣기"가 조건이다.
##
## 새 자원(모델, 글꼴, 소리, 플러그인)을 넣으면 아래 ENTRIES 와 LICENSE_FILES 에 꼭 적을 것.
## 그 파일이 게임 안에 실리도록 export_presets.cfg 의 include_filter 에도 경로를 넣는다.

const GAME := "바운드 듀얼리스트 (Bound Duelist)"

## 만든 사람 이름(가명·팀 이름). 실명은 넣지 않는다: 이 저장소와 게임은 누구나 볼 수 있다.
const MAKER := "오이지 스튜디오 (Oiji Studio)"

## [제목, 줄들]
const ENTRIES := [
	["기획 · 개발", [MAKER, "코드 작성 도움: Claude (Anthropic)"]],
	["캐릭터 모델", ["Quaternius (quaternius.com)", "Universal Base Characters, Modular Character Outfits - Fantasy", "CC0 1.0 퍼블릭 도메인"]],
	["무기 · 옷 장식 모델", [MAKER + " 오리지널 (Blender 로 직접 만듦)"]],
	["나무 · 덤불 · 바위 모델", ["Quaternius (quaternius.com) — Ultimate Stylized Nature, CC0 1.0 퍼블릭 도메인", "블렌더로 이 게임에 맞게 다듬어 사용"]],
	["이펙트 그림", ["Kenney (www.kenney.nl) — Particle Pack, CC0 1.0 퍼블릭 도메인", "바닥 금·검기·불길의 움직임: 이 게임의 오리지널"]],
	["몸 동작", ["Mixamo (Adobe, mixamo.com) 의 동작을 이 게임 몸에 맞게 바꿔 사용", "게임 안에서만 사용 (동작 자료를 따로 떼어 쓰거나 나눠 줄 수 없음)",
			"Quaternius (quaternius.com) — Universal Animation Library 1·2, CC0 1.0 퍼블릭 도메인"]],
	["글꼴", ["Pretendard — Kil Hyung-jin (SIL Open Font License 1.1)", "Black Han Sans — The Black Han Sans Project Authors (SIL Open Font License 1.1)"]],
	["효과음 · 음악", ["\"Oculus Audio Pack 01\" by Oculus VR, LLC — CC BY 4.0", "(developers.meta.com/vr/downloads/package/oculus-audio-pack-1) — 잘라 붙이고 합성 소리와 섞어 사용",
			"VS Chamber Orchestra: Community Edition — Versilian Studios, CC0 1.0 (배경음악 오케스트라 녹음)",
			"Kenney (www.kenney.nl) — Impact Sounds, RPG Audio, CC0 1.0", "작곡과 나머지 합성 소리: 이 게임의 오리지널"]],
	["게임 엔진", ["Godot Engine (godotengine.org) — MIT 라이선스", "© 2014-present Godot Engine contributors, © 2007-2014 Juan Linietsky, Ariel Manzur"]],
	["온라인 연결 (Windows)", ["godot webrtc-native — MIT 라이선스", "libdatachannel, libjuice (MPL 2.0), libsrtp, usrsctp (BSD), Mbed TLS (Apache 2.0), plog (MIT)"]],
	["방 코드 연결 도움", ["PeerJS 공개 연결 서버 (peerjs.com)"]],
]

## 게임 안에 함께 싣는 허가 글 [제목, 경로]. 없는 파일(예: 웹 버전의 webrtc)은 건너뛴다.
const LICENSE_FILES := [
	["Pretendard 글꼴", "res://fonts/Pretendard-OFL.txt"],
	["Black Han Sans 글꼴", "res://fonts/BlackHanSans-OFL.txt"],
	["캐릭터 모델 출처", "res://assets/characters/LICENSE.md"],
	["몸 동작 출처", "res://assets/motions/LICENSE.md"],
	["나무·바위 모델 출처", "res://assets/nature/LICENSE.md"],
	["이펙트 그림 출처", "res://assets/fx/LICENSE.md"],
	["소리 출처", "res://audio/CREDITS.md"],
	["Oculus Audio Pack 01 (CC BY 4.0)", "res://audio/LICENSE-CC-BY-4.0.txt"],
	["godot webrtc-native", "res://webrtc/LICENSE.webrtc-native"],
	["libdatachannel", "res://webrtc/LICENSE.libdatachannel"],
	["libjuice", "res://webrtc/LICENSE.libjuice"],
	["libsrtp", "res://webrtc/LICENSE.libsrtp"],
	["Mbed TLS", "res://webrtc/LICENSE.mbedtls"],
	["plog", "res://webrtc/LICENSE.plog"],
	["usrsctp", "res://webrtc/LICENSE.usrsctp"],
]


## 화면 맨 위에 보이는 짧은 목록
static func summary() -> String:
	var out := ""
	for e in ENTRIES:
		out += "%s\n" % e[0]
		for line in e[1]:
			out += "    %s\n" % line
		out += "\n"
	return out.strip_edges()


## 실린 허가 글 파일 중 실제로 있는 것 [제목, 내용]
static func license_files() -> Array:
	var out := []
	for f in LICENSE_FILES:
		if FileAccess.file_exists(f[1]):
			var text := FileAccess.get_file_as_string(f[1])
			if text != "":
				out.append([f[0], text.strip_edges()])
	return out


## Godot 엔진과 엔진 안에 든 부품들의 저작권·허가 글 (엔진이 직접 알려 준다)
static func engine_text() -> String:
	var out := "Godot Engine\n\n" + Engine.get_license_text().strip_edges() + "\n\n"
	out += "Godot 엔진 안에 든 부품\n\n"
	for c in Engine.get_copyright_info():
		out += "- %s\n" % c.name
		for part in c.parts:
			for who in part.copyright:
				out += "    © %s\n" % who
			out += "    라이선스: %s\n" % part.license
	out += "\n"
	var lic := Engine.get_license_info()
	for name in lic:
		out += "---- %s ----\n\n%s\n\n" % [name, str(lic[name]).strip_edges()]
	return out.strip_edges()


## 전체 글 (CREDITS.txt 와 화면의 '전체 글 보기')
static func full_text() -> String:
	var out := "%s\n\n%s\n\n" % [GAME, summary()]
	for f in license_files():
		out += "==================== %s ====================\n\n%s\n\n" % [f[0], f[1]]
	out += "==================== Godot Engine ====================\n\n" + engine_text() + "\n"
	return out
