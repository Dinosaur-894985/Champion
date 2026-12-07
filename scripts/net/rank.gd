class_name Rank
extends RefCounted
## 빠른 대전 실력 점수 (엘로 방식). user://progress.cfg 의 [online] 칸에 둔다.
##
## - 처음은 1000점. 이기면 오르고 지면 내린다. 강한 상대를 이기면 많이, 약한 상대에게 지면 많이 움직인다.
## - 처음 몇 경기(배치 경기)는 크게 움직여 제자리를 빨리 찾는다.
## - 등급(구간)은 빠른 대전에서 비슷한 사람을 먼저 찾는 데 쓴다 (scripts/net/net_room.gd quick).
## - 친구와 대결(방 코드)은 점수에 넣지 않는다.
##
## 서버가 없으니 점수는 각자 컴퓨터에 있다 (스팀에 올리면 스팀 순위표로 옮길 수 있다).

const START := 1000
const MIN_RATING := 100
const MAX_RATING := 3000
const PLACEMENT := 5            # 처음 이 경기 수까지는 크게 움직인다
const K_PLACEMENT := 48.0
const K_NORMAL := 24.0
## 등급: 이 점수 이상이면 그 등급 (낮은 것부터)
const BANDS := [0, 950, 1100, 1250]
const BAND_NAMES := ["브론즈", "실버", "골드", "다이아"]
const BAND_COLORS := [Color(0.85, 0.6, 0.4), Color(0.82, 0.86, 0.92), Color(1.0, 0.82, 0.3), Color(0.55, 0.9, 1.0)]


static func rating() -> int:
	return int(Progress.get_value("online", "rating", START))


static func games() -> int:
	return int(Progress.get_value("online", "games", 0))


static func wins() -> int:
	return int(Progress.get_value("online", "wins", 0))


static func band(r: int) -> int:
	var b := 0
	for i in BANDS.size():
		if r >= BANDS[i]:
			b = i
	return b


static func band_name(r: int) -> String:
	return BAND_NAMES[band(r)]


static func placing() -> bool:
	return games() < PLACEMENT


## "골드 1130점 · 12전 7승" (배치 중이면 "배치 경기 2/5")
static func describe() -> String:
	var g := games()
	if g < PLACEMENT:
		return "배치 경기 %d/%d  ·  지금 %s %d점" % [g, PLACEMENT, band_name(rating()), rating()]
	return "%s %d점  ·  %d전 %d승" % [band_name(rating()), rating(), g, wins()]


## 이길 확률 (엘로)
static func expected(mine: int, theirs: int) -> float:
	return 1.0 / (1.0 + pow(10.0, float(theirs - mine) / 400.0))


## 점수가 얼마나 움직일까 (기록은 하지 않는다)
static func delta_for(won: bool, mine: int, theirs: int, games_played: int) -> int:
	var k := K_PLACEMENT if games_played < PLACEMENT else K_NORMAL
	var d := roundi(k * ((1.0 if won else 0.0) - expected(mine, theirs)))
	if won:
		d = maxi(d, 1)    # 이기면 적어도 1점
	else:
		d = mini(d, -1)
	return d


## 경기 결과를 기록하고 {"before", "after", "delta", "band_up", "band_down"} 를 돌려준다
static func record(won: bool, theirs: int) -> Dictionary:
	var before := rating()
	var d := delta_for(won, before, clampi(theirs, MIN_RATING, MAX_RATING), games())
	var after := clampi(before + d, MIN_RATING, MAX_RATING)
	Progress.set_value("online", "rating", after)
	Progress.set_value("online", "games", games() + 1)
	if won:
		Progress.set_value("online", "wins", wins() + 1)
	clear_pending()
	return {"before": before, "after": after, "delta": after - before,
		"band_up": band(after) > band(before), "band_down": band(after) < band(before)}


# ---------------- 도망 막기 ----------------
# 빠른 대전 경기를 시작할 때 "진 것으로" 미리 적어 둔다. 경기를 끝까지 하면 지운다.
# 게임을 끄거나 중간에 스스로 나가면 다음에 켤 때(또는 나갈 때) 진 것으로 들어간다.
# 상대 쪽 인터넷이 끊긴 것은 내 탓이 아니니 지운다 (점수 그대로).

static func set_pending(theirs: int) -> void:
	Progress.set_value("online", "pending", theirs)


static func clear_pending() -> void:
	if int(Progress.get_value("online", "pending", 0)) != 0:
		Progress.set_value("online", "pending", 0)


## 게임을 켤 때 부른다: 지난번에 빠른 대전 도중에 꺼졌으면 진 것으로 넣는다. 넣었으면 결과를, 아니면 {}
static func settle_pending() -> Dictionary:
	var theirs := int(Progress.get_value("online", "pending", 0))
	if theirs <= 0:
		return {}
	return record(false, theirs)
