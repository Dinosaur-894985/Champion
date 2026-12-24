class_name Emote
## 감정 표현 표와 동작 모양. C 를 꾹 누르면 나오는 원형 메뉴(scripts/ui/emote_wheel.gd)에서 고른다.
##
##  - 한 손으로 하는 표현(인사, 덤벼 …)은 걷거나 달리거나 뛰면서도 할 수 있다: 다리는 그대로 움직이고
##    빈손(또는 자루에서 뗀 왼손)과 고개·허리만 움직인다 (BodyRig._emote_pose, 1인칭은 EmoteKit).
##  - full 인 것(승리 포즈)은 온몸 동작이라 멈춰 서서 한다. 내 화면은 잠깐 내 캐릭터를 앞에서 비춘다 (EmoteStage).
##  - 보이는 모습만 바꾼다. 공격·막기·맞는 판정과 이동 빠르기는 그대로고, 싸우기 시작하면 바로 멈춘다.
##
## 새 표현을 넣으려면: LIST 와 ORDER 에 한 줄, arm()/body()/view() 에 모양, EmoteWheel.draw_icon 에 그림.

## name: 메뉴 이름, line: 머리 위에 뜨는 말, len: 길이(초), shape: 손 모양 (HandShapes)
const LIST := {
	"wave": {"name": "인사", "line": "안녕!", "len": 2.0, "shape": "open"},
	"thumb": {"name": "최고야", "line": "최고야!", "len": 1.7, "shape": "thumb_up"},
	"point": {"name": "저기!", "line": "저기!", "len": 1.6, "shape": "point"},
	"bow": {"name": "예의 인사", "line": "잘 부탁드립니다", "len": 2.0, "shape": "open"},
	"victory": {"name": "승리 포즈", "line": "이겼다!", "len": 3.4, "shape": "", "full": "victory_a"},
	"laugh": {"name": "웃기", "line": "하하하!", "len": 2.2, "shape": "relaxed"},
	"taunt": {"name": "덤벼", "line": "덤벼!", "len": 1.9, "shape": "open"},
	"cheer": {"name": "기합", "line": "가자!", "len": 1.7, "shape": "fist"},
}
## 메뉴에서 위부터 시계 방향
const ORDER := ["wave", "thumb", "point", "bow", "victory", "laugh", "taunt", "cheer"]

## 상대 AI 가 받아 주는 표현
const REPLY := {"wave": "wave", "thumb": "bow", "bow": "bow", "point": "taunt", "victory": "taunt",
		"laugh": "taunt", "taunt": "cheer", "cheer": "taunt"}

const FADE_IN := 0.2
const FADE_OUT := 0.28


static func has(id: String) -> bool:
	return LIST.has(id)


static func is_full(id: String) -> bool:
	return LIST.has(id) and LIST[id].has("full")


static func length(id: String) -> float:
	return float(LIST[id].len)


## 시간 t 에서 표현이 얼마나 나와 있나 (0~1)
static func env(id: String, t: float) -> float:
	var n := length(id)
	return smoothstep(0.0, FADE_IN, t) * (1.0 - smoothstep(n - FADE_OUT, n, t))


## 지금 손 모양. 덤벼는 손가락을 까딱까딱 접는다
static func shape(id: String, t: float) -> String:
	if id == "taunt" and _curl(t) > 0.5:
		return "fist"
	return str(LIST[id].shape)


static func _curl(t: float) -> float:
	return 0.5 - 0.5 * cos(clampf(t - 0.3, 0.0, 1.2) / 0.4 * TAU)


static func _swing(t: float) -> float:
	return sin(clampf(t - 0.12, 0.0, 10.0) * 11.0)


## 3인칭 왼팔: 손목 자리와 손 방향 (몸통 기준. x 오른쪽, y 위, -z 앞).
## dir = 엄지 쪽, side = 손바닥 쪽 (BodyRig._solve_arm)
static func arm(id: String, t: float) -> Dictionary:
	match id:
		"wave":
			var s := _swing(t)
			return {"hand": Vector3(-0.44 + s * 0.085, 0.84, -0.2), "dir": Vector3(1.0, -0.35 * s, 0.1).normalized(),
					"side": Vector3(0, 0, -1), "pole": Vector3(-0.7, -1.0, 0.1)}
		"thumb":
			var push := smoothstep(0.1, 0.35, t) * 0.08 + sin(clampf((t - 0.35) / 0.25, 0.0, 1.0) * PI) * 0.05
			return {"hand": Vector3(-0.42, 0.6, -0.32 - push), "dir": Vector3(0, 1, 0.05).normalized(),
					"side": Vector3(1, 0, 0), "pole": Vector3(-0.5, -1.0, 0.2)}
		"point":
			var jab := sin(clampf((t - 0.25) / 0.3, 0.0, 1.0) * PI) * 0.06
			return {"hand": Vector3(-0.34, 0.6, -0.42 - jab), "dir": Vector3(0.75, 0.65, 0).normalized(),
					"side": Vector3(0.65, -0.75, 0), "pole": Vector3(-0.6, -1.0, 0.2)}
		"bow":
			return {"hand": Vector3(-0.06, 0.34, -0.27), "dir": Vector3(0, 1, -0.1).normalized(),
					"side": Vector3(0, 0, 1), "pole": Vector3(-1.0, -0.6, -0.1)}
		"laugh":
			return {"hand": Vector3(-0.1, 0.14 + sin(t * 24.0) * 0.012, -0.25), "dir": Vector3(0.1, 1, 0).normalized(),
					"side": Vector3(0, 0, 1), "pole": Vector3(-1.0, -0.4, 0.2)}
		"taunt":
			var c := _curl(t)
			return {"hand": Vector3(-0.36, 0.48 + c * 0.05, -0.4 + c * 0.05), "dir": Vector3(-1, 0, 0),
					"side": Vector3(0, 1, 0.25).normalized(), "pole": Vector3(-0.5, -1.0, 0.2)}
	# cheer: 왼손은 허리춤에서 주먹을 꽉
	return {"hand": Vector3(-0.33, 0.22, -0.27), "dir": Vector3(0.1, 0.7, -0.7).normalized(),
			"side": Vector3(1, 0, 0), "pole": Vector3(-0.5, -0.6, 1.0)}


## 3인칭 오른팔 (무기를 치켜든다). 비어 있으면 원래 자세 그대로
static func arm_right(id: String, t: float) -> Dictionary:
	if id != "cheer":
		return {}
	var pump := absf(sin(clampf(t - 0.2, 0.0, 1.1) / 0.55 * PI)) * 0.07
	return {"hand": Vector3(0.46, 0.88 + pump, -0.24), "dir": Vector3(0.05, 1.0, -0.12).normalized(),
			"side": Vector3(1, 0, 0), "pole": Vector3(0.7, -1.0, 0.1)}


## 허리 숙이기·비틀기, 고개 (라디안). lean + = 앞으로 숙임, nod + = 고개 숙임
static func body(id: String, t: float) -> Dictionary:
	match id:
		"wave":
			return {"lean": 0.0, "twist": 0.0, "nod": 0.0, "tilt": 0.1 * _swing(t) * 0.5}
		"thumb":
			return {"lean": 0.05, "twist": -0.12, "nod": 0.16 * sin(clampf((t - 0.35) / 0.4, 0.0, 1.0) * PI), "tilt": 0.0}
		"point":
			return {"lean": 0.08, "twist": -0.2, "nod": 0.0, "tilt": 0.0}
		"bow":
			var b := smoothstep(0.1, 0.55, t) * (1.0 - smoothstep(1.25, 1.75, t))
			return {"lean": 0.72 * b, "twist": 0.0, "nod": 0.4 * b, "tilt": 0.0}
		"laugh":
			return {"lean": -0.16 + sin(t * 24.0) * 0.03, "twist": 0.0, "nod": -0.32 + sin(t * 24.0 + 0.6) * 0.06, "tilt": 0.0}
		"taunt":
			return {"lean": -0.08, "twist": -0.15, "nod": -0.14, "tilt": 0.12}
	return {"lean": -0.1, "twist": 0.1, "nod": -0.16, "tilt": 0.0}


## 1인칭 빈손: 카메라 기준 손목 자리, 손가락이 뻗는 쪽(f), 엄지 쪽(th). 왼손 기준 (오른손이면 좌우를 뒤집는다)
static func view(id: String, t: float) -> Dictionary:
	match id:
		"wave":
			var s := _swing(t)
			return {"at": Vector3(-0.2 + s * 0.03, -0.12, -0.46), "f": Vector3(s * 0.38, 1, -0.12), "th": Vector3(1, -s * 0.38, 0)}
		"thumb":
			var push := smoothstep(0.1, 0.35, t) * 0.05
			return {"at": Vector3(-0.19, -0.13, -0.4 - push), "f": Vector3(0.75, 0.05, -0.65), "th": Vector3(0, 1, 0)}
		"point":
			var jab := sin(clampf((t - 0.25) / 0.3, 0.0, 1.0) * PI) * 0.06
			return {"at": Vector3(-0.17, -0.13, -0.38 - jab), "f": Vector3(0.34, 0.3, -1), "th": Vector3(0.6, 0.8, 0.1)}
		"bow":
			return {"at": Vector3(-0.15, -0.2, -0.33), "f": Vector3(1, 0.12, -0.2), "th": Vector3(0, 1, 0)}
		"laugh":
			return {"at": Vector3(-0.15, -0.24 + sin(t * 24.0) * 0.008, -0.34), "f": Vector3(1, 0.1, -0.1), "th": Vector3(0, 1, 0)}
		"taunt":
			var c := _curl(t)
			return {"at": Vector3(-0.18, -0.15 + c * 0.015, -0.42 + c * 0.03), "f": Vector3(0.15, 0.25 + c * 0.35, -1), "th": Vector3(-1, 0, 0)}
	return {"at": Vector3(-0.21, -0.17, -0.38), "f": Vector3(0.2, 0.9, -0.5), "th": Vector3(0.9, 0, 0.3)}


## 1인칭에서 무기를 쥔 왼손(쌍단검·방패 등)을 통째로 옮기는 양 [위치, 회전(라디안)]
static func view_held(id: String, t: float) -> Array:
	match id:
		"wave":
			return [Vector3(0.04, 0.15, -0.03), Vector3(0.15, 0, -_swing(t) * 0.3)]
		"thumb", "point":
			return [Vector3(0.05, 0.1, -0.12), Vector3(0.1, -0.1, 0)]
		"taunt":
			return [Vector3(0.03, 0.09, -0.08), Vector3(0.35 * _curl(t), 0, 0.2)]
		"bow", "laugh":
			return [Vector3(0.12, 0.03, 0.0), Vector3(0, -0.4, -0.3)]
	return [Vector3.ZERO, Vector3.ZERO]


## 1인칭에서 오른손 무기를 옮기는 양 [위치, 회전(라디안)]
static func view_weapon(id: String, t: float) -> Array:
	match id:
		"cheer":
			var pump := absf(sin(clampf(t - 0.2, 0.0, 1.1) / 0.55 * PI))
			return [Vector3(-0.03, 0.09 + pump * 0.06, -0.05), Vector3(0.35, 0, 0)]
		"bow":
			return [Vector3(0.02, -0.08, 0.02), Vector3(-0.25, 0, 0)]
		"laugh":
			return [Vector3(0, -0.03 + sin(t * 24.0) * 0.006, 0), Vector3.ZERO]
	return [Vector3.ZERO, Vector3.ZERO]


## 머리 위에 말을 띄운다 (몸에 붙어 따라간다. 투명해지면 몸과 함께 안 보인다)
static func bubble(rig: Node3D, id: String) -> void:
	var old := rig.get_node_or_null("EmoteBubble")
	if old:
		old.name = "EmoteBubbleOld"
		old.queue_free()
	var l := Label3D.new()
	l.name = "EmoteBubble"
	l.text = str(LIST[id].line)
	l.font = UiStyle.display()
	l.font_size = 64
	l.outline_size = 18
	l.modulate = UiStyle.GOLD
	l.outline_modulate = UiStyle.INK_LINE
	l.pixel_size = 0.0032
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 2.5 if id in ["cheer", "victory"] else 2.12, 0)   # 치켜든 손·무기 위로
	l.scale = Vector3.ONE * 0.3
	rig.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(length(id) - 0.4, 0.4))
	tw.tween_property(l, "modulate:a", 0.0, 0.22)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.22)
	tw.tween_callback(l.queue_free)


static func sound(id: String, at: Variant) -> void:
	match id:
		"cheer", "victory":
			Audio.play("pose", at, -4.0, 1.1)
		_:
			Audio.play("feint", at, -4.0, 1.25)   # 손을 휙 드는 옷깃 소리
