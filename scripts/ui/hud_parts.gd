class_name HudParts
extends RefCounted
## 싸울 때 보이는 HUD 조각들 (그림체에 맞춘 먹선 + 셀 명암):
## - Plate: 비스듬한 남색 판 (내 이름·체력 숫자 뒤)
## - SkillSlot: 특수 스킬 칸 (그림 아이콘, 시계 방향으로 걷히는 쿨타임, 다 차면 반짝)
## - DamageDir: 맞은 방향을 조준점 둘레에 붉은 초승달로 (여러 상대와 싸울 때 특히 도움)
## 모두 다각형 몇 개로 그려 가볍다. 화면이 바뀔 때만(또는 움직이는 동안만) 다시 그린다.

const INK := UiStyle.INK_LINE


## 비스듬한 판 하나 (왼쪽 굵은 색 띠 + 먹선 테두리)
static func skew_poly(r: Rect2, k: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(r.position.x + k, r.position.y), Vector2(r.end.x + k, r.position.y),
			Vector2(r.end.x - k, r.end.y), Vector2(r.position.x - k, r.end.y)])


static func grow_poly(pts: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := Geometry2D.offset_polygon(pts, d, Geometry2D.JOIN_MITER)
	return out[0] if out.size() > 0 else pts


class Plate extends Control:
	var accent := UiStyle.ME
	var k := 10.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var body := HudParts.skew_poly(Rect2(Vector2.ZERO, size), k)
		draw_colored_polygon(HudParts.grow_poly(body, 2.5), HudParts.INK)
		draw_colored_polygon(body, Color(UiStyle.NAVY_DEEP, 0.86))
		# 윗면 밝은 띠 (셀 명암 느낌)
		draw_colored_polygon(HudParts.skew_poly(Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.42)), k * 0.42), Color(1, 1, 1, 0.05))
		# 왼쪽 색 띠
		draw_colored_polygon(HudParts.skew_poly(Rect2(Vector2(0, 0), Vector2(7, size.y)), k), accent)


## 특수 스킬 칸
class SkillSlot extends Control:
	var skill := ""
	var title := ""
	var key := ""
	var active := true
	var ratio := 0.0          # 쿨타임 남은 비율 (1 = 막 씀)
	var left := 0.0           # 남은 초
	var ok := true
	var note := ""            # "기력 부족", "켜짐"
	var on := false           # 켜져 있음 (질주 모드)
	var _ready_at := -10.0    # 쿨타임이 막 끝난 때 (반짝)
	var _was_cd := false
	var _sig := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(96, 92)

	## 매 프레임 값을 넣는다. 바뀐 게 있을 때만 다시 그린다.
	func set_state(r: float, l: float, can: bool, n: String, is_on: bool) -> void:
		var cd := l > 0.0
		if _was_cd and not cd:
			_ready_at = Time.get_ticks_msec() / 1000.0
		_was_cd = cd
		ratio = r
		left = l
		ok = can
		note = n
		on = is_on
		var t := Time.get_ticks_msec() / 1000.0
		var anim := t - _ready_at < 0.6 or on
		var sig := "%d|%d|%s|%s|%s" % [int(r * 60.0), int(ceilf(l)), can, n, is_on]
		if anim or sig != _sig:
			_sig = sig
			queue_redraw()

	func _draw() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		var k := 7.0
		var card := Rect2(Vector2(8, 10), Vector2(size.x - 16, size.y - 10))
		var body := HudParts.skew_poly(card, k)
		var ready := ok and active and left <= 0.0
		var rim := UiStyle.GOLD if ready else Color(0.55, 0.6, 0.75)
		if on:
			rim = SkillFx.C_SPRINT if skill == "sprint" else UiStyle.TEAL
		if not active:
			rim = Color(0.5, 0.55, 0.7)
		draw_colored_polygon(HudParts.grow_poly(body, 3.0), HudParts.INK)
		draw_colored_polygon(body, Color(UiStyle.NAVY_DEEP, 0.9))
		# 아래쪽 색 띠 (준비되면 금빛)
		draw_colored_polygon(HudParts.skew_poly(Rect2(card.position + Vector2(0, card.size.y - 5), Vector2(card.size.x, 5)), k * 5.0 / card.size.y), rim)

		# 아이콘
		var ic := card.position + Vector2(card.size.x / 2.0, 30)
		var col := Color(1, 1, 1, 0.95)
		if not ok and left <= 0.0:
			col = Color(1.0, 0.55, 0.45)      # 기력 부족
		elif left > 0.0:
			col = Color(1, 1, 1, 0.45)
		HudParts.draw_icon(self, skill, ic, 19.0, col)

		# 쿨타임: 아이콘 둘레 고리가 시계 방향으로 걷힌다 + 큰 숫자
		if active and left > 0.0:
			var rr := 25.0
			draw_circle(ic, rr, Color(0, 0, 0, 0.45))
			draw_arc(ic, rr - 2.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - ratio), 40, Color(UiStyle.GOLD, 0.9), 4.0, true)
			var f := UiStyle.display()
			var s := "%d" % int(ceilf(left))
			var fs := 26
			var sz := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var p := ic + Vector2(-sz.x / 2.0, fs * 0.36)
			draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, HudParts.INK)
			draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		# 막 준비됨: 하얀 고리가 퍼지며 번쩍
		var since := t - _ready_at
		if since < 0.6:
			var b := 1.0 - since / 0.6
			draw_colored_polygon(body, Color(1, 1, 1, b * 0.35))
			draw_arc(ic, 20.0 + (1.0 - b) * 26.0, 0.0, TAU, 40, Color(1.0, 0.95, 0.75, b), 3.0 * b + 1.0, true)
		if on:
			var pulse := 0.5 + 0.5 * sin(t * 8.0)
			draw_polyline(HudParts.grow_poly(body, 1.0) + PackedVector2Array([HudParts.grow_poly(body, 1.0)[0]]), Color(rim, 0.5 + pulse * 0.5), 2.0 + pulse, true)

		# 이름 (아래) 또는 상태 글
		var nf := UiStyle.body(800)
		var line := note if note != "" else title
		var nfs := 15
		var nsz := nf.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs)
		var np := Vector2(card.position.x + (card.size.x - nsz.x) / 2.0, card.end.y - 11)
		var ncol := Color(1, 1, 1, 0.95)
		if note == "기력 부족":
			ncol = Color(1.0, 0.6, 0.5)
		elif note == "켜짐":
			ncol = UiStyle.GOLD
		draw_string_outline(nf, np, line, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, 4, HudParts.INK)
		draw_string(nf, np, line, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, ncol)

		# 누를 키: 위 가운데 금색 작은 판 (자동 스킬은 흐린 판)
		var kf := UiStyle.body(850)
		var kfs := 14
		var ksz := kf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs)
		var kw := maxf(ksz.x + 16.0, 30.0)
		var kr := Rect2(Vector2(size.x / 2.0 - kw / 2.0, 0), Vector2(kw, 21))
		var kp := HudParts.skew_poly(kr, 3.0)
		draw_colored_polygon(HudParts.grow_poly(kp, 2.0), HudParts.INK)
		draw_colored_polygon(kp, UiStyle.GOLD if active else Color(0.72, 0.76, 0.86))
		draw_string(kf, Vector2(size.x / 2.0 - ksz.x / 2.0, 15.5), key, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs, UiStyle.INK)


## 스킬 아이콘: 가운데 c, 반지름 s 안에 선과 면으로 그린다
static func draw_icon(ci: CanvasItem, skill: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.5, s * 0.17)
	var P := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * s
	match skill:
		"wall":   # 벽돌 + 위 화살표
			for row in 3:
				var y := 0.25 + row * 0.27
				var off := 0.0 if row % 2 == 0 else 0.3
				for i in 3:
					var x0 := -0.95 + off + i * 0.62
					if x0 > 0.5:
						continue
					ci.draw_rect(Rect2(P.call(x0, y), Vector2(0.52, 0.2) * s), Color(col, col.a * 0.75))
			ci.draw_line(P.call(0.3, 0.1), P.call(0.3, -0.9), col, w, true)
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.3, -1.0), P.call(0.72, -0.5), P.call(-0.12, -0.5)]), col)
		"double_jump":   # 겹친 위 갈매기 두 개
			for i in 2:
				var y := 0.45 - i * 0.62
				ci.draw_polyline(PackedVector2Array([P.call(-0.75, y + 0.35), P.call(0, y - 0.35), P.call(0.75, y + 0.35)]), Color(col, col.a * (0.6 + 0.4 * i)), w * 1.2, true)
		"blink":   # 흐려지는 동그라미 셋 → 화살표
			for i in 3:
				ci.draw_circle(P.call(-0.75 + i * 0.4, 0.0), s * (0.13 + i * 0.03), Color(col, col.a * (0.3 + 0.25 * i)))
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.35, -0.5), P.call(0.95, 0.0), P.call(0.35, 0.5)]), col)
		"grapple":   # 갈고리 + 줄
			ci.draw_line(P.call(-0.9, 0.9), P.call(0.2, -0.2), col, w * 0.7, true)
			ci.draw_line(P.call(0.2, -0.2), P.call(0.55, -0.55), col, w, true)
			ci.draw_arc(P.call(0.55, -0.15), s * 0.4, -PI * 0.5, PI * 0.35, 12, col, w, true)
			ci.draw_arc(P.call(0.15, -0.55), s * 0.4, PI * 0.65, PI * 1.5, 12, col, w, true)
		"haste":   # 바람 줄 셋
			for i in 3:
				var y := -0.55 + i * 0.55
				var x0 := -0.9 + (0.3 if i == 1 else 0.0)
				ci.draw_line(P.call(x0, y), P.call(0.55, y), col, w, true)
				if i != 1:
					ci.draw_arc(P.call(0.55, y - 0.2), s * 0.2, PI * 0.5, PI * 2.2, 10, col, w * 0.8, true)
		"iron_guard":   # 방패
			var sh := PackedVector2Array([P.call(-0.75, -0.8), P.call(0.75, -0.8), P.call(0.75, -0.1), P.call(0, 0.95), P.call(-0.75, -0.1)])
			ci.draw_colored_polygon(sh, col)
			ci.draw_colored_polygon(PackedVector2Array([P.call(0, -0.8), P.call(0.75, -0.8), P.call(0.75, -0.1), P.call(0, 0.95)]), Color(0, 0, 0, 0.25))
		"decoy":   # 사람 둘 (하나는 흐림)
			for i in 2:
				var x := -0.35 + i * 0.6
				var a := col.a * (0.4 if i == 0 else 1.0)
				ci.draw_circle(P.call(x, -0.5), s * 0.25, Color(col, a))
				ci.draw_colored_polygon(PackedVector2Array([P.call(x - 0.42, 0.9), P.call(x - 0.3, -0.12), P.call(x + 0.3, -0.12), P.call(x + 0.42, 0.9)]), Color(col, a))
		"time_slow":   # 모래시계
			ci.draw_line(P.call(-0.65, -0.9), P.call(0.65, -0.9), col, w, true)
			ci.draw_line(P.call(-0.65, 0.9), P.call(0.65, 0.9), col, w, true)
			ci.draw_polyline(PackedVector2Array([P.call(-0.5, -0.9), P.call(0.5, 0.9)]), col, w * 0.8, true)
			ci.draw_polyline(PackedVector2Array([P.call(0.5, -0.9), P.call(-0.5, 0.9)]), col, w * 0.8, true)
			ci.draw_colored_polygon(PackedVector2Array([P.call(-0.3, 0.75), P.call(0.3, 0.75), P.call(0, 0.25)]), col)
		"reflect":   # 둥근 방벽 + 튕기는 화살표
			ci.draw_arc(P.call(0.55, 0), s * 0.95, PI * 0.62, PI * 1.38, 16, col, w * 1.1, true)
			ci.draw_line(P.call(-0.9, 0.55), P.call(-0.35, 0.0), col, w * 0.8, true)
			ci.draw_line(P.call(-0.35, 0.0), P.call(-0.85, -0.5), col, w * 0.8, true)
			ci.draw_colored_polygon(PackedVector2Array([P.call(-1.0, -0.65), P.call(-0.55, -0.62), P.call(-0.9, -0.25)]), col)
		"rewind":   # 왼쪽 삼각형 둘
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.0, -0.65), P.call(0.0, 0.65), P.call(-0.8, 0)]), col)
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.85, -0.65), P.call(0.85, 0.65), P.call(0.05, 0)]), col)
		"mark":   # 과녁
			ci.draw_arc(c, s * 0.75, 0, TAU, 24, col, w * 0.8, true)
			ci.draw_circle(c, s * 0.2, col)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				ci.draw_line(c + d * s * 0.45, c + d * s * 1.0, col, w * 0.8, true)
		"sprint":   # 번개
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.2, -1.0), P.call(-0.6, 0.15), P.call(-0.05, 0.15),
					P.call(-0.3, 1.0), P.call(0.6, -0.2), P.call(0.05, -0.2), P.call(0.35, -1.0)]), col)
		"swap":   # 서로 엇갈리는 화살표 둘
			for k in [1.0, -1.0]:
				ci.draw_line(P.call(-0.85 * k, -0.4 * k), P.call(0.4 * k, -0.4 * k), col, w * 1.1, true)
				ci.draw_colored_polygon(PackedVector2Array([P.call(0.95 * k, -0.4 * k), P.call(0.35 * k, -0.85 * k), P.call(0.35 * k, 0.05 * k)]), col)
		"barricade":   # 땅에서 솟은 돌판 셋
			for i in 3:
				var x := -0.85 + i * 0.6
				var top := -0.6 if i != 1 else -0.9
				ci.draw_colored_polygon(PackedVector2Array([P.call(x, 0.65), P.call(x, top + 0.12), P.call(x + 0.12, top), P.call(x + 0.38, top),
						P.call(x + 0.5, top + 0.12), P.call(x + 0.5, 0.65)]), Color(col, col.a * (1.0 if i == 1 else 0.75)))
			ci.draw_line(P.call(-1.0, 0.88), P.call(1.0, 0.88), col, w, true)
		"steal":   # 별을 움켜쥐려는 고리 화살표
			var st := PackedVector2Array()
			for i in 10:
				st.append(c + Vector2.from_angle(-PI * 0.5 + i * PI * 0.2) * s * (0.5 if i % 2 == 0 else 0.22))
			ci.draw_colored_polygon(st, col)
			ci.draw_arc(c, s * 0.85, PI * 0.35, PI * 1.75, 24, col, w, true)
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.95, -0.25), P.call(0.25, -0.5), P.call(0.8, -0.95)]), col)
		_:
			ci.draw_circle(c, s * 0.5, col)


## 맞은 방향: 조준점 둘레에 붉은 초승달. 1초 동안 사라지며, 몸을 돌리면 방향도 따라 돈다.
class DamageDir extends Control:
	const LIFE := 1.1
	const RADIUS := 132.0
	var _hits: Array = []    # [{dir: Vector3 (월드, 공격한 쪽), t: 남은 시간, k: 세기}]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func add(world_dir: Vector3, strength: float) -> void:
		var d := Vector3(world_dir.x, 0.0, world_dir.z)
		if d.length_squared() < 0.0001:
			return
		d = d.normalized()
		# 같은 쪽에서 또 맞으면 새로 만들지 않고 다시 밝힌다
		for h in _hits:
			if (h.dir as Vector3).dot(d) > 0.94:
				h.dir = d
				h.t = LIFE
				h.k = clampf(maxf(h.k, strength), 0.4, 1.0)
				return
		_hits.append({"dir": d, "t": LIFE, "k": clampf(strength, 0.4, 1.0)})
		if _hits.size() > 4:
			_hits.pop_front()

	func clear() -> void:
		_hits.clear()
		queue_redraw()

	func _process(delta: float) -> void:
		if _hits.is_empty():
			return
		var real := delta / maxf(Engine.time_scale, 0.05)
		for h in _hits:
			h.t -= real
		_hits = _hits.filter(func(h): return h.t > 0.0)
		queue_redraw()

	func _draw() -> void:
		if _hits.is_empty():
			return
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var b := cam.global_transform.basis
		var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
		var right := Vector3(b.x.x, 0, b.x.z).normalized()
		var c := size / 2.0
		for h in _hits:
			var d: Vector3 = h.dir
			# 화면 위 = 앞, 오른쪽 = 오른쪽
			var ang := atan2(d.dot(right), d.dot(fwd)) - PI / 2.0
			var a: float = clampf(float(h.t) / LIFE, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			var half := 0.42
			var r0 := RADIUS
			var thick: float = 9.0 + 7.0 * float(h.k)
			var pts := PackedVector2Array()
			var n := 16
			for i in n + 1:
				var u := float(i) / n
				var aa := ang - half + 2.0 * half * u
				var taper := sin(u * PI)
				pts.append(c + Vector2.from_angle(aa) * (r0 + thick * taper))
			for i in range(n, -1, -1):
				var u := float(i) / n
				var aa := ang - half + 2.0 * half * u
				pts.append(c + Vector2.from_angle(aa) * r0)
			draw_colored_polygon(HudParts.grow_poly(pts, 2.0), Color(HudParts.INK, 0.75 * a))
			draw_colored_polygon(pts, Color(1.0, 0.22, 0.18, 0.95 * a))
			# 바깥으로 향한 작은 화살촉
			var tip: Vector2 = c + Vector2.from_angle(ang) * (r0 + thick + 12.0)
			var side := Vector2.from_angle(ang + PI / 2.0) * 7.0
			var base: Vector2 = c + Vector2.from_angle(ang) * (r0 + thick + 2.0)
			draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(1.0, 0.4, 0.3, 0.95 * a))
