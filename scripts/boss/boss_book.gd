class_name BossBook
extends RefCounted
## 보스 목록: 이름, 맵, 시작 자리, 화면에 나오는 글. 새 보스는 여기 한 칸과 Boss 를 이은 클래스 하나를 더하면 된다.
## 싸움의 규칙은 BossFight, 보스의 움직임은 Colossus·Imugi, 맵은 ColossusLayout·SpireLayout.

const ORDER := ["colossus", "imugi"]
const BOSSES := {
	"colossus": {
		"name": "거상", "title": "묶인 거상", "place": "거상의 제단", "theme": "altar", "layout": "boss",
		"start": Vector3(0, 0.1, 21.0), "boss_at": Vector3(0, 0, -7.0), "fall_ring": true, "best": "best_",
		"goals": {
			1: "발목의 빛나는 봉인을 부숴라",
			2: "내리친 주먹의 손목 봉인을 부숴라  ·  팔을 타고 올라 목덜미도",
			3: "드러난 심장을 쳐라  ·  무너지는 바깥 바닥 조심",
		},
		"down": "지금이다! 심장과 목덜미를 쳐라",
		"cam": [Vector3(-4.6, 1.0, 9.5), Vector3(-2.4, 1.7, 12.5), 3.6, 5.6],
		"end_cam": [13.5, 2.6, 3.2, 1.4],
		"won": "거상을 쓰러뜨렸다!",
		"menu": "묶인 거상이 잠든 제단이에요. 갑옷은 잘 안 다쳐요. 빛나는 봉인을 노리세요",
		"notes": ["발목 봉인 → 내리친 팔을 타고 손목과 목덜미 → 드러난 심장",
			"거상의 돌진을 탑으로 끌어들이면 탑에 깔려요. 던진 바위는 막는 순간을 맞추면 되돌아가요"],
		"info": {"easy": "쉬움 · 거상이 느리고 덜 아파요", "normal": "보통 · 바닥 표시를 보고 바로 움직여야 해요", "hard": "어려움 · 거상이 빠르고 쉬지 않아요"},
		"tips": {
			1: "발을 구르면 퍼지는 고리를 뛰어넘고, 바로 발목 봉인을 치세요",
			2: "주먹이 땅에 박혔을 때가 기회예요. 손목을 치거나 팔을 밟고 올라가세요",
			3: "탑과 기둥이 다시 솟았어요. 거상의 돌진을 탑으로 끌어들여 보세요",
		},
		"beat": "거상을 쓰러뜨렸어요", "lost": "거상의 %d단계에서 쓰러졌어요", "weaker": "남은 사람 수에 맞춰 거상이 약해져요",
	},
	"imugi": {
		"name": "이무기", "title": "묶인 이무기", "place": "승천의 탑", "theme": "spire", "layout": "spire",
		"start": Vector3(0, 0.1, 15.5), "boss_at": Vector3(0, 0, 0), "fall_ring": false, "best": "imugi_best_",
		"goals": {
			1: "머리가 바닥에 박히면 목과 허리의 봉인을 부숴라",
			2: "등에 올라타 등의 봉인을 부숴라  ·  폭풍보다 높이!",
			3: "이마의 여의주를 쳐라  ·  꼭대기에서 끝내자",
		},
		"down": "지금이다! 이마의 여의주를 쳐라",
		"cam": [Vector3(-7.5, 2.2, 17.5), Vector3(-3.0, 1.6, 21.0), 7.0, 15.0],
		"end_cam": [15.0, 5.0, 1.5, 1.0],
		"won": "이무기를 떨어뜨렸다!",
		"menu": "용이 되지 못한 이무기가 탑을 감고 날아다녀요. 바람과 발판을 타고 함께 위로 올라가세요",
		"notes": ["목·허리 봉인 → 등에 올라타 등의 봉인 → 이마의 여의주",
			"단계마다 폭풍이 차올라요. 빠져도 바람이 다시 위로 띄워 줘요. 탑을 휘감으면 다른 층으로 피하세요"],
		"info": {"easy": "쉬움 · 이무기가 느리고 덜 아파요", "normal": "보통 · 바닥 표시를 보고 바로 움직여야 해요", "hard": "어려움 · 이무기가 빠르고 쉬지 않아요"},
		"tips": {
			1: "덮칠 때 마지막에 비키면 머리가 바닥에 박혀요. 그때 목의 봉인을 치세요",
			2: "탑을 휘감으면 위나 아래 층으로 피했다가, 지쳐 멈춘 몸에 올라타 등의 봉인을 치세요",
			3: "번개 구슬은 막는 순간을 맞추면 되돌아가요. 이마의 여의주는 늘 열려 있어요",
		},
		"beat": "이무기를 떨어뜨렸어요", "lost": "이무기의 %d단계에서 쓰러졌어요", "weaker": "남은 사람 수에 맞춰 이무기가 약해져요",
	},
}


static func of(kind: String) -> Dictionary:
	return BOSSES.get(kind, BOSSES.colossus)


static func make(kind: String) -> Boss:
	return Imugi.new() if kind == "imugi" else Colossus.new()


## 지금 싸울 보스: 온라인이면 방장이 고른 것, 아니면 메뉴에서 고른 것
static func current() -> String:
	return known(Net.link().settings.get("boss", "")) if Net.online else chosen()


static func chosen() -> String:
	return known(Progress.get_value("boss", "kind", ""))


static func choose(kind: String) -> void:
	Progress.set_value("boss", "kind", known(kind))


static func known(kind: Variant) -> String:
	return str(kind) if BOSSES.has(str(kind)) else "colossus"
