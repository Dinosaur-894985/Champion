class_name PlayerProfile
extends RefCounted
## 플레이어 닉네임: 게임을 하는 '사람'의 이름. 캐릭터 이름(캐릭터마다 따로, CharacterBuild.name)과는 다르다.
## 경기 화면 내 판·점수판, 처음 화면, 친구와 대결할 때 상대 화면에 보인다.
## user://profile.cfg 에 저장한다 (웹은 브라우저 저장소).
##
## 규칙 (check):
## - 2~12 글자. 한글(완성된 글자), 영어, 숫자, 빈칸, _ - 만. (ㅋㅋ 같은 낱자·이모지·특수문자 안 됨)
## - 빈칸은 가운데 한 칸씩만. 앞뒤 빈칸은 지운다.
## - 욕설·성적인 말, 운영자인 척하는 이름은 막는다 (BANNED). 빈칸·숫자·기호를 끼워 넣어도 잡는다.
## - 숫자·기호만으로 된 이름은 안 된다.

const PATH := "user://profile.cfg"
const NICK_MIN := 2
const NICK_MAX := 12
## 아직 안 정했을 때 화면에 보일 이름
const FALLBACK := "플레이어"

## 막는 낱말 (소문자, 빈칸 없이). 닉네임에서 빈칸·숫자·_·- 를 뺀 뒤 이 글자가 들어 있으면 막는다.
const BANNED := [
	# 운영자·공식인 척
	"운영자", "관리자", "개발자", "운영진", "공식", "admin", "operator", "moderator", "official", "developer",
	# 욕설
	"시발", "씨발", "씨빨", "시빨", "씨바", "씹", "좆", "좃", "병신", "븅신", "빙신", "지랄", "개새", "새끼", "섀끼",
	"닥쳐", "꺼져", "미친놈", "미친년", "또라이", "느금", "니미", "니애미", "애미", "애비", "엠창", "염병",
	"fuck", "fck", "shit", "bitch", "cunt", "dick", "asshole", "bastard", "whore", "slut", "nigg", "fag", "retard",
	# 성적인 말
	"섹스", "쎅스", "보지", "자지", "강간", "야동", "sex", "porn", "rape", "penis", "vagina", "hentai",
	# 혐오·범죄
	"자살", "살인마", "nazi", "hitler", "히틀러",
]

## 마지막으로 정한 닉네임 ("" = 아직 안 정함)
static var nickname := ""
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	var n := clean(str(cfg.get_value("player", "nickname", "")))
	nickname = n if check(n) == "" else ""


## 닉네임을 정했나
static func has_nickname() -> bool:
	ensure_loaded()
	return nickname != ""


## 화면에 보일 닉네임 (아직 안 정했으면 "플레이어")
static func display() -> String:
	ensure_loaded()
	return nickname if nickname != "" else FALLBACK


## 정해서 저장한다. 규칙에 안 맞으면 저장하지 않고 이유를 돌려준다 ("" = 저장함)
static func set_nickname(s: String) -> String:
	var n := clean(s)
	var why := check(n)
	if why != "":
		return why
	ensure_loaded()
	nickname = n
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("player", "nickname", n)
	cfg.save(PATH)
	return ""


## 다듬기: 줄바꿈·탭은 빈칸으로, 앞뒤 빈칸 없애고, 빈칸 여러 개는 하나로
static func clean(s: String) -> String:
	var out := s.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out


## 쓸 수 없는 이유 ("" = 괜찮음). clean 한 뒤의 글자로 부른다.
static func check(n: String) -> String:
	if n.length() < NICK_MIN:
		return "닉네임은 %d글자 이상이어야 해요" % NICK_MIN
	if n.length() > NICK_MAX:
		return "닉네임은 %d글자까지예요" % NICK_MAX
	for i in n.length():
		if not _allowed(n.unicode_at(i)):
			return "한글, 영어, 숫자, 빈칸, _ - 만 쓸 수 있어요"
	var bare := _plain(n, false)
	if bare == "":
		return "숫자·기호만으로는 만들 수 없어요"
	var leet := _plain(n, true)
	# GM 은 짧아서 앞에 올 때만 막는다 (GM_홍길동, gm1 등)
	if bare.begins_with("gm") or leet.begins_with("gm"):
		return "운영자로 오해할 수 있는 이름은 쓸 수 없어요"
	for w in BANNED:
		if bare.contains(w) or leet.contains(w):
			return "쓸 수 없는 낱말이 들어 있어요"
	return ""


## 처음 정할 때 미리 채워 둘 이름. 예) 결투사4821
static func suggest() -> String:
	return "결투사%04d" % (randi() % 10000)


static func _allowed(c: int) -> bool:
	return (c >= 0xAC00 and c <= 0xD7A3) \
		or (c >= 0x61 and c <= 0x7A) or (c >= 0x41 and c <= 0x5A) \
		or (c >= 0x30 and c <= 0x39) \
		or c == 0x20 or c == 0x5F or c == 0x2D


## 금칙어를 찾기 위한 모양: 소문자, 빈칸·_·- 를 뺀다. 숫자는 빼거나("시1발" → "시발"),
## leet 이면 닮은 영어 글자로 바꾼다 ("sh1t" → "shit")
static func _plain(n: String, leet: bool) -> String:
	var out := ""
	for i in n.length():
		var ch := n[i].to_lower()
		if ch in [" ", "_", "-"]:
			continue
		if ch >= "0" and ch <= "9":
			if not leet:
				continue
			ch = {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s"}.get(ch, "")
		out += ch
	return out
