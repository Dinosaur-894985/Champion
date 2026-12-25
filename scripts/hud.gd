extends CanvasLayer
## 화면 표시: 조준점, 체력과 기력, 상대 체력, 알림 글자, 맞았을 때 붉은 테두리, 메뉴.

signal menu_choice(choice: String)

const BUILD_EDITOR := preload("res://scripts/ui/build_editor.gd")
const DIR_INDICATOR := preload("res://scripts/ui/dir_indicator.gd")
const SETTINGS_MENU := preload("res://scripts/ui/settings_menu.gd")
const START_SCREEN := preload("res://scripts/ui/start_screen.gd")
const NICK_DIALOG := preload("res://scripts/ui/nickname_dialog.gd")

## '뒤로' 를 누르면 돌아갈 메뉴 (start / pause / win / lose)
var menu_return := "start"
var _player: Player
var _slots := []          # 스킬 칸: {"skill", "panel", "fill", "name", "key", "time"}
var _haste_label: Label
var _skill_vignette: TextureRect
var _enemy_name: Label
var _enemy_stamina: HudBar
var _editor: Control
var _settings: Control
var _fps: Label
var _net_label: Label   # 온라인: 핑과 연결 상태 (왼쪽 아래)

var _root: Control
var _crosshair: Control
var _dir_ind: Control
var _stamina_bar: HudBar
var _stamina_box: Control
var _ult: UltMeter
var _gauge_label: Label
var _gauge_ready := false
var _ammo_label: Label
var _ammo_name := "수리검"
var _enemy_gauge: HudBar
var _hp_bar: HudBar
var _hp_num: Label
var _hp_max: Label
var _enemy_dmg: Label
var _enemy_dmg_sum := 0
var _enemy_dmg_t := 0.0
var _damage_dir: Control
var _match_fx: MatchFx
var _wheel: EmoteWheel          # 감정 표현 메뉴 (C 꾹)
var _my_name: Label
var _hp_box: Control
var _enemy_box: Control
var _enemy_bar: HudBar
var _board: ScoreBoard
var _stats: Label
var _stats_panel: Control
var _help: Label
var _help_panel: Control
var _help_col: VBoxContainer
var _help_baked: BakedPanel
var _help_chip: Control
var _big_sub: Label
var _home_button: Button
var _fight: Control
var _big_tween: Tween
var _sub_tween: Tween
var _event_tween: Tween
var _event_label: Label
var _zip_hint: Label      # 짚라인 끝에 서면 "F 짚라인 타기" (조준점 아래)
var _big_label: Label
var _vignette: TextureRect
var _counter_vignette: TextureRect
var _counter := 0.0
var _overlay: Control
var _map_backdrop: MapBackdrop   # 맵을 고르는 메뉴 뒤의 맵 사진
var _menu_title: Label
var _menu_sub: Label
var _menu_buttons: VBoxContainer
var _menu_box: VBoxContainer     # 보통 메뉴에서 버튼 줄이 들어가는 곳
var _start: Control              # 처음 화면 (scripts/ui/start_screen.gd)
var _nick_dialog: Control        # 닉네임 정하기 창 (scripts/ui/nickname_dialog.gd)
var _pulse := 0.0
var _damage_flash := 0.0
var _low_hp := false
var _mode := "practice"
var _menu_kind := ""
var _away := false               # 경기 중 창을 벗어나 조용히 멈춘 상태
var _away_hint: Label            # 웹: 돌아왔을 때 "화면을 누르면 이어서 해요"


## 조작법. {행동} 자리에는 설정에서 고른 키 이름이 들어간다 (scripts/settings/game_settings.gd)
const HELP_TEXT := "{move}  이동    {jump}  점프\n앞으로 가면 저절로 점점 빨라져 달림\n{move_left} / {move_right} / {move_back} 두 번 빠르게  그쪽으로 피하기\n{crouch}  앉기 — 달리다 누르면 슬라이딩 ({emote} 톡 쳐도 됨 · 슬라이딩 중 {jump}: 점프)\n{emote} 꾹  감정 표현 — 마우스로 고르고 떼기 (움직이면서도 됨)\n벽을 보고 {move_forward} + {jump}  벽 타고 오르기 / 벽 옆을 달리다 {jump}  벽 달리기\n{attack} 연타  연속기 — 이어 누를 때 마우스를 위/아래로 움직이면 갈래가 바뀜\n    옆 네 번: 회전 베기 / 위로 이어: 쪼개기 / 아래로 이어: 꿰뚫기\n달리며 {attack}  달려 찌르기 / 슬라이딩 중 {attack}  다리 베기(넘어뜨림)\n벽을 달리다(벽 차고 뛴 직후) {attack}  벽 차고 베기\n{attack} 길게  차지 베기    {heavy_attack}  보조 동작: 내려찍기 (막기를 깨뜨림)\n수리검: {heavy_attack} 던지기 (6장, 빛나는 떨어진 것에 다가가면 끌려와 주움 · 공중에서도 던짐) · {attack} 길게 놓으면 세 장 · 맨몸: 주먹과 발차기\n{block}  막기 — 그냥 막아도 피해 절반 · 위/옆/아래 방향까지 맞추면 완벽 막기(상대 휘청, 바로 반격)\n{grab}  잡아 던지기 · 금 간 돌기둥을 쳐서 상대 쪽으로 쓰러뜨리기\n바람 발판을 밟으면 높이 날아오름 → 날아가며 {attack}하면 낙하 찍기\n휘두르기 시작 직후 {block}/{grab}  속임수 · 아슬하게 피한 직후 {attack}  반격\n{skill1} / {skill2}  특수 스킬    {special}  무기 필살기    Esc  메뉴"
const HELP2_TEXT := "높은 곳에서 {attack} (아래를 보며)  낙하 찍기\n공중에서 {attack}  공중 베기\n난간에 매달림  {jump} 올라서기 / {attack} 뛰어올라 베기 / {move_back} 놓기\n짚라인 끝에서 {grab}  타기 (양쪽 다) · 공중에서 줄에 닿으면 바라보는 쪽으로 이어 타기 (내릴 땐 {jump})\n강한 공격으로 상대를 낭떠러지로 밀어 떨어뜨리기"


class Crosshair extends Control:
	var pulse := 0.0

	func _draw() -> void:
		var c := size * 0.5
		var gap := 5.0 + pulse * 6.0
		var arm := 7.0
		var col := Color(1, 1, 1, 0.9).lerp(Color(1.0, 0.55, 0.3), pulse)
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * gap + Vector2(1, 1), c + d * (gap + arm) + Vector2(1, 1), Color(0, 0, 0, 0.5), 2.0)
			draw_line(c + d * gap, c + d * (gap + arm), col, 2.0)
		draw_circle(c, 1.5, col)


## 필살기 게이지: 둥근 고리가 차오르고, 다 차면 빛나며 누를 키를 보여 준다
class UltMeter extends Control:
	## 필살기 게이지 (아래 가운데 동그라미).
	## 가득 차면 글씨 대신 게이지 자체가 반짝인다: 터지는 고리 → 금빛으로 찬 원 + 빛 번짐 +
	## 비스듬히 지나가는 반짝임 + 도는 빛 꼬리 두 개 + 튀어 오르는 불티.
	## 그리는 횟수를 아끼려고 꾸밈은 삼각형 묶음 두 번(_tris)으로 한꺼번에 그린다.
	const SPARKS := 12
	var ratio := 0.0
	var key := "R"
	var charged := false:
		set(v):
			if v and not charged:
				_full_at = Time.get_ticks_msec() / 1000.0
			charged = v
	var _full_at := -10.0
	var _pts := PackedVector2Array()
	var _cols := PackedColorArray()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _tri(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
		_pts.append_array([a, b, c])
		_cols.append_array([ca, cb, cc])

	## 두 원 사이 띠 (안쪽 색 → 바깥 색으로 부드럽게)
	func _band(c: Vector2, r0: float, r1: float, c0: Color, c1: Color, seg := 32) -> void:
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := Vector2(cos(a0), sin(a0))
			var d1 := Vector2(cos(a1), sin(a1))
			_tri(c + d0 * r0, c + d1 * r0, c + d1 * r1, c0, c0, c1)
			_tri(c + d0 * r0, c + d1 * r1, c + d0 * r1, c0, c1, c1)

	func _flush() -> void:
		if _pts.is_empty():
			return
		var idx := PackedInt32Array()
		idx.resize(_pts.size())
		for i in _pts.size():
			idx[i] = i
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, _pts, _cols)
		_pts = PackedVector2Array()
		_cols = PackedColorArray()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 4.0
		var t := Time.get_ticks_msec() / 1000.0
		var gold := UiStyle.GOLD
		if not charged:
			# 먹선 테두리 + 남색 원 + 아래 절반 짙은 셀 명암, 금빛 고리가 차오른다
			draw_circle(c, r + 2.5, UiStyle.INK_LINE)
			draw_circle(c, r, Color(UiStyle.NAVY_DEEP, 0.92))
			draw_arc(c, r * 0.5, 0.15, PI - 0.15, 24, Color(0, 0, 0, 0.18), r * 0.9, true)
			draw_arc(c, r - 6.0, 0.0, TAU, 48, Color(1, 1, 1, 0.1), 8.0, true)
			if ratio > 0.0:
				var end := -PI / 2.0 + TAU * ratio
				draw_arc(c, r - 6.0, -PI / 2.0, end, 48, gold, 8.0, true)
				draw_arc(c, r - 3.5, -PI / 2.0, end, 48, gold.lightened(0.45), 2.0, true)
				draw_circle(c + Vector2.from_angle(end) * (r - 6.0), 5.0, Color(1, 0.97, 0.85))
			draw_arc(c, r - 11.0, 0.0, TAU, 40, Color(UiStyle.INK_LINE, 0.8), 1.5, true)
			var f2 := UiStyle.display()
			var txt := "%d%%" % int(floor(ratio * 100.0))
			var fs2 := 24
			var sz2 := f2.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2)
			draw_string(f2, c + Vector2(-sz2.x / 2.0, fs2 * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 1, 1, 0.9))
			return

		var since := t - _full_at
		var burst := clampf(1.0 - since / 0.7, 0.0, 1.0)      # 막 찬 순간 0.7초
		var pulse := 0.5 + 0.5 * sin(t * 7.0)
		var hot := Color(1.0, 0.97, 0.85)
		# 막 찬 순간엔 '퐁' 하고 커졌다가 돌아온다
		var pop := 1.0 + 0.22 * burst * burst
		draw_set_transform(c * (1.0 - pop), 0.0, Vector2(pop, pop))

		# 1) 빛 번짐 + 금빛으로 꽉 찬 원 + 비스듬히 지나가는 반짝임
		_band(c, r - 2.0, r + 12.0 + pulse * 6.0 + burst * 10.0, Color(gold, 0.45 + pulse * 0.2), Color(gold, 0.0))
		_band(c, 0.0, r, Color(0.55, 0.32, 0.04, 0.85), Color(gold.lerp(hot, 0.15 + pulse * 0.2), 0.95), 24)
		var sweep := fposmod(t * 0.8, 1.6) - 0.3          # 1.6초마다 한 번 (나머지는 쉼)
		if sweep < 1.0:
			var dir := Vector2(1, -1).normalized()
			var nrm := Vector2(1, 1).normalized()
			var off := lerpf(-r * 1.4, r * 1.4, sweep)
			var w := r * 0.28
			var band := PackedVector2Array([c + nrm * (off - w) - dir * r * 2.0, c + nrm * (off - w) + dir * r * 2.0,
					c + nrm * (off + w) + dir * r * 2.0, c + nrm * (off + w) - dir * r * 2.0])
			var circ := PackedVector2Array()
			for i in 24:
				circ.append(c + Vector2.from_angle(TAU * i / 24.0) * (r - 1.0))
			for poly in Geometry2D.intersect_polygons(circ, band):
				var tr := Geometry2D.triangulate_polygon(poly)
				for j in range(0, tr.size(), 3):
					_tri(poly[tr[j]], poly[tr[j + 1]], poly[tr[j + 2]], Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.38))
		# 막 찬 순간 원 전체가 하얗게 번쩍
		if burst > 0.0:
			_band(c, 0.0, r, Color(1, 1, 1, burst * 0.75), Color(1, 1, 1, burst * 0.4), 24)
		_flush()

		# 2) 테두리: 금빛 ↔ 흰빛으로 맥박치듯
		draw_arc(c, r - 3.0, 0.0, TAU, 48, gold.lerp(Color.WHITE, pulse * 0.6), 4.0 + pulse * 2.0, true)

		# 3) 테두리를 도는 빛 꼬리 두 개
		for h in 2:
			var head := t * 4.2 + h * PI
			var n := 10
			for i in n:
				var a0 := head - 1.1 * float(i) / n
				var a1 := head - 1.1 * float(i + 1) / n
				var k0 := 1.0 - float(i) / n
				var k1 := 1.0 - float(i + 1) / n
				var d0 := Vector2.from_angle(a0)
				var d1 := Vector2.from_angle(a1)
				var ca := Color(hot, k0 * 0.95)
				var cb := Color(hot, k1 * 0.95)
				var w0 := 1.0 + 2.5 * k0
				var w1 := 1.0 + 2.5 * k1
				_tri(c + d0 * (r - 3.0 - w0), c + d0 * (r - 3.0 + w0), c + d1 * (r - 3.0 + w1), ca, ca, cb)
				_tri(c + d0 * (r - 3.0 - w0), c + d1 * (r - 3.0 + w1), c + d1 * (r - 3.0 - w1), ca, cb, cb)

		# 4) 불티: 테두리에서 바깥 위로 튀어 오르며 사라진다 (난수 대신 번호로 정한 값 → 게임 난수와 무관)
		for i in SPARKS:
			var seed := float(i) * 0.6180339
			var life := 0.9 + fposmod(seed * 3.7, 0.5)
			var ph := fposmod(t / life + seed, 1.0)
			var a := TAU * fposmod(seed * 1.9, 1.0) + ph * 0.6
			var p := c + Vector2.from_angle(a) * (r + 2.0 + ph * (16.0 + 10.0 * fposmod(seed * 5.3, 1.0))) + Vector2(0, -ph * 14.0)
			var s := (4.2 + 2.0 * fposmod(seed * 7.1, 1.0)) * (1.0 - ph * 0.6)
			var col := Color(hot if i % 3 == 0 else gold, (1.0 - ph) * 0.95)
			_tri(p + Vector2(0, -s * 1.6), p + Vector2(s * 0.6, 0), p + Vector2(0, s * 1.6), col, col, col)
			_tri(p + Vector2(0, -s * 1.6), p + Vector2(0, s * 1.6), p + Vector2(-s * 0.6, 0), col, col, col)

		# 5) 막 찬 순간 퍼져 나가는 충격 고리 두 겹
		if burst > 0.0:
			for q in 2:
				var b := clampf(1.0 - (since - q * 0.12) / 0.6, 0.0, 1.0)
				if b <= 0.0 or b >= 1.0:
					continue
				var rr := r + (1.0 - b) * (46.0 + q * 18.0)
				_band(c, rr - 2.0 - 4.0 * b, rr, Color(hot, 0.0), Color(hot, b * 0.9), 32)
				_band(c, rr, rr + 2.0, Color(hot, b * 0.9), Color(gold, 0.0), 32)
		_flush()

		# 6) 가운데 키 글자
		var f := UiStyle.display()
		var fs := 40
		var sz := f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tp := c + Vector2(-sz.x / 2.0, fs * 0.36)
		draw_string_outline(f, tp, key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.25, 0.12, 0.0, 0.9))
		draw_string(f, tp, key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 점수판 (위 가운데): [내 이름 ◆◇] [2 라운드] [◇◆ 상대 이름]
class ScoreBoard extends Control:
	var me := ""
	var foe := ""
	var wins := [0, 0]
	var need := 2
	var round_no := 1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _plate(x0: float, x1: float, col: Color, k: float, ink := false) -> void:
		var h := size.y
		var pts := PackedVector2Array([Vector2(x0 + k, 0), Vector2(x1 + k, 0), Vector2(x1 - k, h), Vector2(x0 - k, h)])
		if ink:
			draw_colored_polygon(HudParts.grow_poly(pts, 2.5), UiStyle.INK_LINE)
		draw_colored_polygon(pts, col)
		if ink:
			# 셀 명암: 아래쪽 짙은 띠
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + k * 0.3, h * 0.65), Vector2(x1 + k * 0.3, h * 0.65), Vector2(x1 - k, h), Vector2(x0 - k, h)]), Color(0, 0, 0, 0.14))

	func _text(t: String, x: float, align: int, fs: int, col: Color, f: Font = null) -> void:
		if f == null:
			f = UiStyle.display()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var px := x if align == 0 else (x - w if align == 2 else x - w / 2.0)
		var y := size.y / 2.0 + fs * 0.36
		draw_string_outline(f, Vector2(px, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.02, 0.03, 0.08, 0.7))
		draw_string(f, Vector2(px, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	func _pip(c: Vector2, on: bool, col: Color) -> void:
		var r := 7.0
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		if on:
			draw_colored_polygon(pts, col)
			draw_circle(c, 2.0, Color(1, 1, 1, 0.8))
		else:
			draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
			pts.append(pts[0])
			draw_polyline(pts, Color(1, 1, 1, 0.5), 2.0, true)

	func _draw() -> void:
		var w := size.x
		var mid := w / 2.0
		var k := 8.0
		var cw := 130.0
		_plate(30, mid - cw / 2.0 - 6, Color(UiStyle.NAVY_DEEP, 0.88), k, true)
		_plate(mid + cw / 2.0 + 6, w - 30, Color(UiStyle.NAVY_DEEP, 0.88), k, true)
		_plate(30, 38, UiStyle.ME, k)
		_plate(w - 38, w - 30, UiStyle.FOE, k)
		_plate(mid - cw / 2.0, mid + cw / 2.0, UiStyle.GOLD, k, true)
		var center := "단판 승부" if need <= 1 else ("결승 라운드" if wins[0] == need - 1 and wins[1] == need - 1 else "%d 라운드" % round_no)
		_text(center, mid, 1, 19, UiStyle.INK)
		# 이긴 라운드 표시: 가운데 쪽부터 채운다
		var pip_w := 0.0
		if need > 1:
			pip_w = need * 20.0 + 6.0
			for i in need:
				_pip(Vector2(mid - cw / 2.0 - 22 - i * 20, size.y / 2.0), i < int(wins[0]), UiStyle.ME)
				_pip(Vector2(mid + cw / 2.0 + 22 + i * 20, size.y / 2.0), i < int(wins[1]), UiStyle.FOE)
		_text(me, mid - cw / 2.0 - 18 - pip_w, 2, 20, Color.WHITE)
		_text(foe, mid + cw / 2.0 + 18 + pip_w, 0, 20, Color.WHITE)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)
	_away_hint = _chip_label("화면을 누르면 이어서 해요", 24)
	_away_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_away_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_away_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_away_hint.z_index = 10
	_away_hint.visible = false
	_root.add_child(_away_hint)

	# 맞았을 때 화면 가장자리가 붉어진다
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.7, 0, 0, 0), Color(0.7, 0, 0, 0), Color(0.6, 0, 0, 0.85)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 1.05)
	tex.width = 256
	tex.height = 256
	_vignette = TextureRect.new()
	_vignette.texture = tex
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_root.add_child(_vignette)

	# 회피 반격 기회: 화면 가장자리가 푸르게 빛난다
	var cgrad := Gradient.new()
	cgrad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	cgrad.colors = PackedColorArray([Color(0.3, 0.8, 1, 0), Color(0.3, 0.8, 1, 0), Color(0.35, 0.85, 1.0, 0.75)])
	var ctex := GradientTexture2D.new()
	ctex.gradient = cgrad
	ctex.fill = GradientTexture2D.FILL_RADIAL
	ctex.fill_from = Vector2(0.5, 0.5)
	ctex.fill_to = Vector2(1.05, 1.05)
	ctex.width = 256
	ctex.height = 256
	_counter_vignette = TextureRect.new()
	_counter_vignette.texture = ctex
	_counter_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_counter_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_counter_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_vignette.modulate.a = 0.0
	_root.add_child(_counter_vignette)

	# 싸울 때만 보이는 것들을 한데 모은 판 (메뉴가 열리면 통째로 숨긴다)
	_fight = Control.new()
	_fight.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fight)
	# 맞은 방향 (조준점 둘레 붉은 초승달)
	_damage_dir = HudParts.DamageDir.new()
	_damage_dir.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fight.add_child(_damage_dir)
	_wheel = EmoteWheel.new()
	_fight.add_child(_wheel)

	# 스킬 테두리 빛: 시간 감속(파랑), 질주 모드(금빛), 표식 당함(붉은 보라), 투명(옅은 하늘)
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	sgrad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.7)])
	var stex := GradientTexture2D.new()
	stex.gradient = sgrad
	stex.fill = GradientTexture2D.FILL_RADIAL
	stex.fill_from = Vector2(0.5, 0.5)
	stex.fill_to = Vector2(1.05, 1.05)
	stex.width = 256
	stex.height = 256
	_skill_vignette = TextureRect.new()
	_skill_vignette.texture = stex
	_skill_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_skill_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skill_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_vignette.modulate = Color(1, 1, 1, 0)
	_fight.add_child(_skill_vignette)

	_crosshair = Crosshair.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)
	# 공격/막기 방향 표시 (조준점 둘레)
	_dir_ind = DIR_INDICATOR.new()
	_dir_ind.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dir_ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dir_ind)

	# 내 판 (왼쪽 아래): 이름, 체력 숫자, 체력 막대, 기력 막대
	_hp_box = Control.new()
	_hp_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hp_box.position = Vector2(40, -112)
	_hp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fight.add_child(_hp_box)
	var plate := HudParts.Plate.new()
	plate.position = Vector2(4, -6)
	plate.size = Vector2(368, 36)
	_hp_box.add_child(plate)
	_my_name = _label("", 21, UiStyle.display())
	_my_name.position = Vector2(22, 0)
	_hp_box.add_child(_my_name)
	_hp_num = _label("", 30, UiStyle.display())
	_hp_num.position = Vector2(150, -9)
	_hp_num.size = Vector2(150, 40)
	_hp_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_box.add_child(_hp_num)
	_hp_max = _label("", 16, UiStyle.display())
	_hp_max.position = Vector2(302, 3)
	_hp_max.size = Vector2(60, 24)
	_hp_max.modulate = Color(1, 1, 1, 0.6)
	_hp_box.add_child(_hp_max)
	_hp_bar = HudBar.new()
	_hp_bar.color = UiStyle.ME
	_hp_bar.segment = 25.0
	_hp_bar.position = Vector2(0, 34)
	_hp_bar.size = Vector2(380, 24)
	_hp_box.add_child(_hp_bar)
	_stamina_bar = HudBar.new()
	_stamina_bar.color = Color(0.98, 0.82, 0.38)
	_stamina_bar.position = Vector2(-4, 64)
	_stamina_bar.size = Vector2(300, 9)
	_stamina_bar.skew = 1.0
	_hp_box.add_child(_stamina_bar)
	var st_label := _chip_label("기력", 12)
	st_label.position = Vector2(306, 58)
	_hp_box.add_child(st_label)
	_stamina_box = _hp_box

	# 필살기 (아래 가운데): 둥근 게이지. 다 차면 빛나며 "V" 를 보여 준다
	_ult = UltMeter.new()
	_ult.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ult.position = Vector2(-48, -128)
	_ult.size = Vector2(96, 96)
	_fight.add_child(_ult)
	_gauge_label = _chip_label("", 14)
	_gauge_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gauge_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gauge_label.position = Vector2(0, -32)
	_gauge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fight.add_child(_gauge_label)
	# 수리검 수 (던지는 무기일 때만, 필살기 위)
	_ammo_label = _small_label("")
	_ammo_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ammo_label.position = Vector2(-160, -158)
	_ammo_label.size = Vector2(320, 22)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ammo_label.add_theme_font_size_override("font_size", 16)
	_fight.add_child(_ammo_label)

	# 점수판 + 상대 체력 (위 가운데)
	_enemy_box = Control.new()
	_enemy_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_enemy_box.position = Vector2(-300, 18)
	_enemy_box.size = Vector2(600, 110)
	_enemy_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fight.add_child(_enemy_box)
	_board = ScoreBoard.new()
	_board.position = Vector2(0, 0)
	_board.size = Vector2(600, 40)
	_enemy_box.add_child(_board)
	_enemy_bar = HudBar.new()
	_enemy_bar.color = UiStyle.FOE
	_enemy_bar.segment = 25.0
	_enemy_bar.mirror = true
	_enemy_bar.position = Vector2(40, 48)
	_enemy_bar.size = Vector2(520, 20)
	_enemy_box.add_child(_enemy_bar)
	_enemy_stamina = HudBar.new()
	_enemy_stamina.color = Color(0.98, 0.82, 0.38, 0.9)
	_enemy_stamina.mirror = true
	_enemy_stamina.skew = 1.0
	_enemy_stamina.position = Vector2(300, 72)
	_enemy_stamina.size = Vector2(258, 6)
	_enemy_box.add_child(_enemy_stamina)
	_enemy_gauge = HudBar.new()
	_enemy_gauge.color = Color(1.0, 0.72, 0.15, 0.95)
	_enemy_gauge.skew = 1.0
	_enemy_gauge.position = Vector2(44, 72)
	_enemy_gauge.size = Vector2(250, 6)
	_enemy_gauge.set_value_now(0, 100)
	_enemy_box.add_child(_enemy_gauge)
	_enemy_name = _chip_label("", 14)
	_enemy_name.position = Vector2(300, 84)
	_enemy_name.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_enemy_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_box.add_child(_enemy_name)
	# 상대에게 넣은 피해: 막대 끝에 "-45" 가 떴다가 사라진다 (이어 때리면 더해짐)
	_enemy_dmg = _label("", 26, UiStyle.display())
	_enemy_dmg.add_theme_color_override("font_color", Color(1.0, 0.93, 0.8))
	_enemy_dmg.add_theme_color_override("font_outline_color", UiStyle.INK_LINE)
	_enemy_dmg.add_theme_constant_override("outline_size", 7)
	_enemy_dmg.size = Vector2(90, 30)
	_enemy_dmg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_dmg.modulate.a = 0.0
	_enemy_box.add_child(_enemy_dmg)

	# 특수 스킬 칸 (오른쪽 아래)
	for i in 2:
		_slots.append(_make_slot(i))
	_haste_label = Label.new()
	_haste_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_haste_label.position = Vector2(-160, -190)
	_haste_label.size = Vector2(320, 24)
	_haste_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_haste_label.add_theme_font_size_override("font_size", 18)
	_haste_label.modulate = Color(0.55, 1.0, 0.7)
	_fight.add_child(_haste_label)

	# 조작법 (왼쪽 위, 판 안). F1 로 접고 편다
	_help_panel = PanelContainer.new()
	_help_panel.position = Vector2(20, 18)
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(UiStyle.NAVY_DEEP, 0.55), Color(1, 1, 1, 0.08), 1, 8, 14))
	_fight.add_child(_help_panel)
	# 긴 조작법 글은 한 번만 그려 그림 한 장으로 붙여 둔다 (글자마다 따로 그리면 매 화면 천 번 넘게 그린다)
	_help_baked = BakedPanel.new(_root.theme)
	_help_panel.add_child(_help_baked)
	_help_col = _help_baked.content as VBoxContainer
	_help_col.add_theme_constant_override("separation", 6)
	var help_head := _label("조작법   ·   F1 접기", 14)
	help_head.add_theme_color_override("font_color", UiStyle.GOLD)
	help_head.add_theme_font_override("font", UiStyle.body(800))
	_help_col.add_child(help_head)
	_help = Label.new()
	_help.text = GameSettings.fill(HELP_TEXT)
	_help.add_theme_font_size_override("font_size", 14)
	_help.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	_help.add_theme_constant_override("line_spacing", 1)
	_help_col.add_child(_help)
	# 접었을 때: 작은 표 하나만
	_help_chip = PanelContainer.new()
	_help_chip.position = Vector2(20, 18)
	_help_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_chip.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(UiStyle.NAVY_DEEP, 0.55), Color(1, 1, 1, 0.08), 1, 6, 8))
	var chip := _label("F1  조작법 보기      Esc  메뉴", 14)
	chip.modulate = Color(1, 1, 1, 0.8)
	_help_chip.add_child(chip)
	_fight.add_child(_help_chip)

	# 기록 (오른쪽 위)
	_stats_panel = PanelContainer.new()
	_stats_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_stats_panel.position = Vector2(-264, 18)
	_stats_panel.custom_minimum_size = Vector2(244, 0)
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(UiStyle.NAVY_DEEP, 0.55), Color(1, 1, 1, 0.08), 1, 8, 14))
	_fight.add_child(_stats_panel)
	_stats = Label.new()
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.add_theme_font_size_override("font_size", 17)
	_stats_panel.add_child(_stats)

	# 알림 글자 ("튕겨내기!" 등, 조준점 아래)
	_event_label = Label.new()
	_event_label.set_anchors_preset(Control.PRESET_CENTER)
	_event_label.size = Vector2(600, 40)
	_event_label.position = Vector2(-300, 40)
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_label.add_theme_font_override("font", UiStyle.display())
	_event_label.add_theme_font_size_override("font_size", 32)
	_event_label.add_theme_constant_override("outline_size", 10)
	_event_label.modulate.a = 0.0
	_root.add_child(_event_label)

	_zip_hint = Label.new()
	_zip_hint.set_anchors_preset(Control.PRESET_CENTER)
	_zip_hint.size = Vector2(400, 30)
	_zip_hint.position = Vector2(-200, 92)
	_zip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zip_hint.add_theme_font_size_override("font_size", 20)
	_zip_hint.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	_zip_hint.add_theme_constant_override("outline_size", 6)
	_zip_hint.visible = false
	_root.add_child(_zip_hint)

	# 큰 글자 (3, 2, 1, 싸워라!, 승리!)
	_big_label = Label.new()
	_big_label.set_anchors_preset(Control.PRESET_CENTER)
	_big_label.size = Vector2(1000, 140)
	_big_label.position = Vector2(-500, -210)
	_big_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big_label.add_theme_font_override("font", UiStyle.display())
	_big_label.add_theme_font_size_override("font_size", 104)
	_big_label.add_theme_constant_override("outline_size", 18)
	_big_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.12, 0.9))
	_big_label.pivot_offset = Vector2(500, 70)
	_big_label.modulate.a = 0.0
	_root.add_child(_big_label)

	# 큰 글자 밑 작은 줄 ("2 : 1" 같은 라운드 점수)
	_big_sub = Label.new()
	_big_sub.set_anchors_preset(Control.PRESET_CENTER)
	_big_sub.size = Vector2(1000, 50)
	_big_sub.position = Vector2(-500, -76)
	_big_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big_sub.add_theme_font_override("font", UiStyle.display())
	_big_sub.add_theme_font_size_override("font_size", 36)
	_big_sub.add_theme_constant_override("outline_size", 10)
	_big_sub.modulate.a = 0.0
	_root.add_child(_big_sub)

	# 초당 화면 수 (설정에서 켰을 때만, 왼쪽 아래 구석)
	_fps = Label.new()
	_fps.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_fps.position = Vector2(24, -28)
	_fps.add_theme_font_size_override("font_size", 15)
	_fps.visible = false
	_root.add_child(_fps)
	_net_label = Label.new()
	_net_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_net_label.position = Vector2(44, -30)   # 기력 막대 바로 아래 (겹치지 않게)
	_net_label.add_theme_font_size_override("font_size", 15)
	_net_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_net_label.add_theme_constant_override("outline_size", 4)
	_net_label.visible = false
	_root.add_child(_net_label)

	# 경기 순간 연출 (나 VS 상대, 3·2·1, 싸워라!, 마지막 한 방) — scripts/ui/match_fx.gd
	_match_fx = MatchFx.new()
	_root.add_child(_match_fx)

	_overlay = _make_overlay()
	_root.add_child(_overlay)
	_start = START_SCREEN.new()
	_start.visible = false
	_start.choice.connect(func(c: String): menu_choice.emit(c))
	_root.add_child(_start)
	set_mode("practice")


func _make_theme() -> Theme:
	# 모든 화면 공통 모양 (scripts/ui/ui_style.gd). 글꼴을 게임에 넣어 두어 웹에서도 똑같이 보인다.
	UiStyle.attach_animations(get_tree())
	return UiStyle.make_theme()


func _small_label(text: String) -> Label:
	return _label(text, 14)


## 작은 남색 판 위의 글자 (밝은 경기장 위에서도 또렷하게)
func _chip_label(text: String, font_size: int) -> Label:
	var l := _label(text, font_size)
	l.add_theme_font_override("font", UiStyle.body(750))
	var sb := UiStyle.panel_box(Color(UiStyle.NAVY_DEEP, 0.78), Color(UiStyle.INK_LINE, 0.9), 1, 4, 0)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", sb)
	l.add_theme_constant_override("outline_size", 0)
	return l


func _label(text: String, font_size: int, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	if font:
		l.add_theme_font_override("font", font)
	return l


func _make_overlay() -> Control:
	# 뒤 경기장이 비치는 짙은 남색 막 + 비스듬한 색 띠 (scripts/ui/ui_style.gd 의 색)
	var panel := Backdrop.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_backdrop = MapBackdrop.new()
	panel.add_child(_map_backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	_menu_box = box
	_menu_title = Label.new()
	_menu_title.add_theme_font_override("font", UiStyle.display())
	_menu_title.add_theme_font_size_override("font_size", 72)
	_menu_title.add_theme_constant_override("outline_size", 12)
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_menu_title)
	# 제목 밑 금색 줄
	var line_box := CenterContainer.new()
	var line := ColorRect.new()
	line.color = UiStyle.GOLD
	line.custom_minimum_size = Vector2(96, 5)
	line_box.add_child(line)
	box.add_child(line_box)
	_menu_sub = Label.new()
	_menu_sub.add_theme_font_size_override("font_size", 20)
	_menu_sub.add_theme_color_override("font_color", Color(0.86, 0.9, 1.0))
	_menu_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_menu_sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	box.add_child(spacer)
	_menu_buttons = VBoxContainer.new()
	_menu_buttons.add_theme_constant_override("separation", 10)
	box.add_child(_menu_buttons)
	# 오른쪽 위: 어느 메뉴에서든 처음 화면으로
	_home_button = UiStyle.icon_button("처음 화면", "home", 190, 50)
	_home_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_home_button.offset_left = -230
	_home_button.offset_right = -40
	_home_button.offset_top = 32
	_home_button.offset_bottom = 82
	_home_button.add_theme_font_size_override("font_size", 18)
	_home_button.tooltip_text = "처음 화면으로 돌아가요"
	_home_button.pressed.connect(func(): menu_choice.emit("home"))
	_home_button.set_meta("sfx", "ui_back")
	panel.add_child(_home_button)
	return panel


## 메뉴 뒤 막: 짙은 남색 + 왼쪽 아래와 오른쪽 위의 비스듬한 색 띠
class Backdrop extends Control:
	const VEIL := 0.78
	const PHOTO_VEIL := [0.28, 0.62]   # 맵 사진이 깔렸을 때: 양옆은 맵이 잘 보이게, 글자가 있는 가운데는 짙게
	var photo := false:
		set(v):
			if v != photo:
				photo = v
				queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if photo:
			var side := Color(UiStyle.NAVY_DEEP, PHOTO_VEIL[0])
			var mid := Color(UiStyle.NAVY_DEEP, PHOTO_VEIL[1])
			var xs := [0.0, w * 0.2, w * 0.8, w]
			var cs := [side, mid, mid, side]
			for i in 3:
				draw_polygon(PackedVector2Array([Vector2(xs[i], 0), Vector2(xs[i + 1], 0), Vector2(xs[i + 1], h), Vector2(xs[i], h)]),
						PackedColorArray([cs[i], cs[i + 1], cs[i + 1], cs[i]]))
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.NAVY_DEEP, VEIL))
		var k := h * 0.35
		draw_colored_polygon(PackedVector2Array([Vector2(-40, h), Vector2(w * 0.10, h), Vector2(w * 0.10 + k * 0.6, h * 0.4), Vector2(-40 + k * 0.6, h * 0.4)]), Color(UiStyle.TEAL, 0.10))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.12, h), Vector2(w * 0.135, h), Vector2(w * 0.135 + k * 0.6, h * 0.4), Vector2(w * 0.12 + k * 0.6, h * 0.4)]), Color(UiStyle.GOLD, 0.22))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.86, 0), Vector2(w + 40, 0), Vector2(w + 40 - k * 0.6, h * 0.6), Vector2(w * 0.86 - k * 0.6, h * 0.6)]), Color(UiStyle.CORAL, 0.10))


func _add_button(text: String, choice: String, primary: bool = false, width: int = 360) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 54 if primary else 46)
	b.add_theme_font_size_override("font_size", 21 if primary else 18)
	if primary:
		b.theme_type_variation = "PrimaryButton"
	b.pressed.connect(func(): menu_choice.emit(choice))
	# 누를 때 소리 (scripts/audio/audio.gd 가 버튼마다 자동으로 붙인다)
	b.set_meta("sfx", "ui_back" if choice == "back" else ("ui_confirm" if primary else "ui_click"))
	_menu_buttons.add_child(b)


## 처음 화면 버튼: 묶음 네 개만 보이고, 묶음을 누르면 같은 자리에서 그 안의 버튼으로 바뀐다.
## 새 메뉴는 알맞은 묶음의 items 에 [이름, 설명, 선택] 한 줄을 더하면 된다.
const HOME_GROUPS := {
	"play": {"title": "대전하기", "desc": "AI와 대결 · 거대 보스전 · 온라인 대전", "items": [
		["AI와 대결", "난이도와 인원(1대1~1대3)을 골라서", "opponent"],
		["거대 보스전", "묶인 거상 · 하늘을 나는 이무기에게 올라타기", "boss_menu"],
		["온라인 대전", "빠른 대전 · 친구와 방 코드 · 2대2", "online"]]},
	"train": {"title": "연습하기", "desc": "연습장 · 튜토리얼", "items": [
		["연습장", "허수아비 · 표적 · 에임 · 대련", "practice"],
		["튜토리얼", "조작을 하나씩 배우기", "tutorial"]]},
	"me": {"title": "내 캐릭터", "desc": "캐릭터 만들기 · 전적", "items": [
		["캐릭터 만들기", "능력치 · 무기 · 스킬 · 옷", "build"],
		["전적", "캐릭터 · 무기별 승률", "records"]]},
}

## 처음 화면에서 열려 있는 묶음 ("" = 맨 위). 상대 고르기 등에서 '뒤로' 오거나 캐릭터를 바꿔
## 다시 불러와도 보던 묶음이 그대로 나오게 기억한다. '처음 화면으로'를 고르면 맨 위로.
static var home_group := ""


func open_home_group(group: String) -> void:
	home_group = group
	show_menu("start")


func _add_home_buttons() -> void:
	_start.set_group(HOME_GROUPS[home_group].title if home_group != "" else "")
	if home_group != "":
		for i in HOME_GROUPS[home_group].items.size():
			var it: Array = HOME_GROUPS[home_group].items[i]
			_add_home_button(it[0], it[1], func(): menu_choice.emit(it[2]), i == 0)
		_add_home_button("뒤로", "", open_home_group.bind(""), false, "ui_back")
		return
	var first_time := not Tutorial.is_done()
	if first_time:
		# 처음 하는 사람: 튜토리얼을 맨 위에, 눈에 띄게
		_add_home_button("튜토리얼", "처음이라면 여기부터!", func(): menu_choice.emit("tutorial"), true)
	for g in HOME_GROUPS:
		_add_home_button(HOME_GROUPS[g].title, HOME_GROUPS[g].desc, open_home_group.bind(g), g == "play" and not first_time)
	if not OS.has_feature("web"):
		_add_home_button("게임 종료", "", func(): menu_choice.emit("quit"))


## 비스듬한 큰 판 (줄마다 조금씩 어긋나게: start_screen.stagger)
func _add_home_button(text: String, desc: String, action: Callable, primary := false, sfx := "") -> void:
	var b: Button = START_SCREEN.make_button(text, desc, primary)
	b.pressed.connect(action)
	b.set_meta("sfx", sfx if sfx != "" else ("ui_confirm" if primary else "ui_click"))
	var m := MarginContainer.new()
	m.add_child(b)
	_menu_buttons.add_child(m)


## kind: "start", "pause", "win", "lose", "opponent"(상대 고르기), "presets"(정해진 상대 목록),
## "tutorial_done"(튜토리얼을 마쳤다)
func show_menu(kind: String) -> void:
	if _player:
		_player.emotes.cancel_wheel()
	if kind in ["start", "pause", "win", "lose", "tutorial_done", "aim_done", "boss_win", "boss_lose"]:
		menu_return = kind
	_menu_kind = kind
	_forget_away()
	for c in _menu_buttons.get_children():
		c.queue_free()
	_use_start(kind == "start")
	var my_build := _player.build.summary() if _player else ""
	var mk := kind
	if Net.online and kind in ["win", "lose"]:
		mk = "team_result" if Net.link().team else "online_result"   # 친구와 대결 결과: AI 난이도 말고 다시 대결만
	elif kind == "team_lobby" and Net.link().team == null:
		_menu_kind = "online"   # 그사이 방이 닫혔다
		kind = "online"
		mk = kind
	match mk:
		"start":
			# 왼쪽 버튼 줄, 오른쪽 내 캐릭터, 오른쪽 위 설정 (scripts/ui/start_screen.gd)
			var slots := CharacterBuild.load_all_slots()
			var active := CharacterBuild.active_slot() if Game.test_player_build == null else -1
			_start.show_build(_player.build if _player else null, slots, active)
			_start.set_nick(PlayerProfile.display())
			GameUpdater.node.check()
			# 닉네임을 아직 안 정했으면 처음 한 번 묻는다 (점검 스크립트로 켰을 때는 묻지 않는다)
			if not PlayerProfile.has_nickname() and get_tree().get_script() == null:
				open_nickname.call_deferred(true)
			_add_home_buttons()
		"pause":
			_menu_title.text = "일시정지"
			if _mode == "tutorial":
				_menu_sub.text = "튜토리얼 중"
				_add_button("계속하기", "resume", true)
				_add_button("이 단계 건너뛰기", "tut_skip")
				_add_button("튜토리얼 그만두기 (처음 화면)", "home")
				_add_button("설정 (감도 · 키 · 화면 · 소리)", "settings")
			elif Net.online:
				# 온라인: 게임은 멈추지 않는다. 다시 하기나 다른 상대는 경기가 끝난 뒤에
				_menu_sub.text = match_line() + "\n\n게임은 멈추지 않아요! 상대는 계속 움직여요"
				_add_button("계속하기", "resume", true)
				if Net.link().team and Net.link().team.is_host() and Net.link().team.humans() > 1:
					_add_note("내가 방장이라, 나가면 친구들 경기도 끝나요")
				_add_button("경기 나가기 (처음 화면)", "home")
				_add_button("설정 (감도 · 키 · 화면 · 소리)", "settings")
			elif _mode == "aim":
				_menu_sub.text = "에임 연습  ·  " + Arena.map_name(Game.aim_map) + "\n\n내 캐릭터:  " + my_build
				_add_button("계속하기", "resume", true)
				_add_button("처음부터 다시", "retry")
				_add_button("연습장으로", "practice")
				_add_button("처음 화면으로", "home")
				_add_button("설정 (감도 · 키 · 화면 · 소리)", "settings")
			elif _mode == "boss":
				_menu_sub.text = "거대 보스전  ·  " + str(BossBook.of(BossBook.current()).title) + "  ·  " + Duelist.DIFFICULTY_NAMES.get(Game.ai_difficulty(), "") + "\n\n내 캐릭터:  " + my_build
				_add_button("계속하기", "resume", true)
				_add_button("처음부터 다시", "retry")
				_add_button("보스 · 난이도 · 캐릭터 바꾸기", "boss_menu")
				_add_button("처음 화면으로", "home")
				_add_button("설정 (감도 · 키 · 화면 · 소리)", "settings")
			else:
				_menu_sub.text = (match_line() if _mode == "duel" else "연습장") + "\n\n내 캐릭터:  " + my_build
				if Net.link().in_quick():
					_add_note("사람 상대를 찾는 중이에요 (%s). 찾으면 바로 경기로 가요  ·  '처음 화면으로'는 찾는 화면으로 가요" % _clock(Net.link().search_time()))
				_add_button("계속하기", "resume", true)
				_add_button("처음부터 다시" if _mode != "duel" else "경기 처음부터 다시", "retry")
				_add_button("처음 화면으로", "home")
				_add_button("캐릭터 만들기", "build")
				if _mode == "duel":
					_add_button("다른 상대 고르기", "opponent")
					_add_button("연습장으로", "practice")
				else:
					_add_button("AI와 대결", "opponent")
				_add_button("설정 (감도 · 키 · 화면 · 소리)", "settings")
		"online_result":
			_menu_title.text = "승리!" if kind == "win" else "패배"
			_menu_sub.text = "%s%s %s%s" % [_enemy_title, "을(를)" if kind == "win" else "에게", "이겼어요" if kind == "win" else "졌어요", _score_text()]
			_add_result_panel(kind == "win")
			var rk: Dictionary = result.get("rank", {})
			if not rk.is_empty():
				_add_rank_change(rk)
			_add_note("둘 다 '다시 대결'을 누르면 같은 상대와 새 경기를 시작해요")
			_add_button("다시 대결", "retry", true)
			if not rk.is_empty():
				_add_button("새 상대 찾기 (빠른 대전)", "online_quick")
			_add_button("처음 화면으로", "home")
		"team_result":
			_menu_title.text = "승리!" if kind == "win" else "패배"
			_menu_sub.text = "우리 팀이 %s%s" % ["이겼어요" if kind == "win" else "졌어요", _score_text()]
			_add_result_panel(kind == "win")
			_add_team_again("같은 팀으로 다시 대결", "대기방으로 (팀 · 맵 바꾸기)")
		"team_lobby":
			_team_lobby()
		"online":
			_menu_title.text = "온라인 대전"
			_menu_sub.text = "내 점수:  " + Rank.describe()
			if not NetRoom.supported():
				_add_note("이 버전에는 온라인 연결 부품이 없어요. 최신 버전을 받아 주세요")
			_add_character_row()
			_add_button("빠른 대전  ·  실력 비슷한 사람과 바로", "online_quick", true)
			_add_note("이기면 점수가 오르고 등급이 바뀌어요 (브론즈 · 실버 · 골드 · 다이아)  ·  3판 2선승, 경기장 랜덤")
			_add_section("친구와 대결 (방 코드)")
			_add_note("한 명이 방을 만들어 코드를 알려 주면 친구가 코드로 들어와요. 2대2 방은 넷까지, 빈자리는 AI가 채워요. 보스전은 둘부터 넷까지 한편이에요")
			_add_rounds_row()
			_add_rules_row()
			_add_arena_row()
			_add_room_row()
			_add_join_row()
			_add_net_status()
			_add_button("뒤로", "back")
		"rules":
			_rules_menu()
		"online_search":
			_menu_title.text = "상대를 찾는 중"
			_menu_sub.text = "내 점수:  " + Rank.describe()
			_add_search_info()
			_add_net_status()
			_add_button("기다리는 동안 AI와 연습  ·  찾으면 바로 이동", "online_practice", true)
			_add_button("취소", "online_cancel")
		"online_wait":
			_menu_title.text = "방을 만들었어요"
			_menu_sub.text = "친구에게 아래 코드를 알려 주세요.\n친구가 '친구와 대결'에서 이 코드를 넣으면 바로 시작해요."
			_add_room_code()
			var rules := PartyRules.names(PartyRules.chosen())
			if rules != "":
				_add_note("변칙 규칙:  " + rules)
			_add_net_status()
			_add_button("취소", "online_cancel")
		"win":
			_menu_title.text = "승리!"
			_menu_sub.text = "%s을(를) 이겼어요  ·  %s%s" % [_enemy_title, Duelist.DIFFICULTY_NAMES.get(Game.ai_difficulty(), ""), _score_text()]
			_add_result_panel(true)
			if Game.ai_difficulty() != "hard":
				_add_note("이번엔 '%s'에 도전해 볼까요? (다른 상대 고르기 → 난이도)" % Duelist.DIFFICULTY_NAMES["hard" if Game.ai_difficulty() == "normal" else "normal"])
			_add_button("다시 대결", "retry", true)
			_add_button("다른 상대 고르기", "opponent")
			_add_button("캐릭터 만들기", "build")
			_add_button("처음 화면으로", "home")
		"lose":
			_menu_title.text = "패배"
			_menu_sub.text = "%s에게 졌어요  ·  %s%s" % [_enemy_title, Duelist.DIFFICULTY_NAMES.get(Game.ai_difficulty(), ""), _score_text()]
			_add_result_panel(false)
			_add_note(GameSettings.fill("빛나는 칼을 보면 막거나({block}) 옆으로 피하세요({move_left} 또는 {move_right} 두 번 빠르게)"))
			if Game.ai_difficulty() != "easy":
				_add_note("너무 어렵다면 난이도를 낮춰 보세요 (다른 상대 고르기 → 난이도)")
			_add_button("다시 대결", "retry", true)
			_add_button("다른 상대 고르기", "opponent")
			_add_button("캐릭터 만들기", "build")
			_add_button("처음 화면으로", "home")
		"boss":
			_menu_title.text = "거대 보스전"
			var book := BossBook.of(BossBook.chosen())
			_menu_sub.text = book.menu
			_add_boss_row()
			_add_character_row()
			_add_difficulty_row(false)
			var best := BossFight.best_time(Game.ai_difficulty())
			_add_note(str(book.info[Game.ai_difficulty()]) + ("  ·  가장 빠른 승리 " + Records.clock(best) if best > 0.0 else ""))
			for line in book.notes:
				_add_note(line)
			_add_button("혼자 싸우러 가기", "boss", true)
			_add_button("친구와 함께  ·  방 만들기 (2~4명)", "team_open_boss")
			_add_button("뒤로", "back")
		"boss_win", "boss_lose":
			var bw := kind == "boss_win"
			var foe := BossBook.of(str(boss_result.get("kind", "")))
			_menu_title.text = "승리!" if bw else "패배"
			var lv := str(boss_result.get("level", Game.ai_difficulty()))
			_menu_sub.text = str(foe.beat) + "  ·  %s" % Duelist.DIFFICULTY_NAMES.get(lv, "") if bw \
					else (str(foe.lost) + "  ·  %s") % [int(boss_result.get("phase", 1)), Duelist.DIFFICULTY_NAMES.get(lv, "")]
			_add_result_panel(bw)
			if Net.online:
				if not bw:
					_add_note(foe.tips[int(boss_result.get("phase", 1))])
				_add_team_again("같은 친구들과 다시 도전", "대기방으로 (보스 · 난이도 바꾸기)")
			else:
				if bw:
					_add_note(("새 기록! " if boss_result.get("new", false) else "가장 빠른 승리  ") + Records.clock(float(boss_result.get("best", 0.0))))
				else:
					_add_note(foe.tips[int(boss_result.get("phase", 1))])
					if Game.ai_difficulty() != "easy":
						_add_note("너무 어렵다면 난이도를 낮춰 보세요")
				_add_button("다시 도전", "retry", true)
				_add_button("보스 · 난이도 · 캐릭터 바꾸기", "boss_menu")
				_add_button("처음 화면으로", "home")
		"aim_done":
			_menu_title.text = "에임 연습 끝!"
			var r: Array = aim_result if aim_result.size() == 3 else [0, 0, false]
			_menu_sub.text = "%s 에서 표적 %d개를 맞혔어요\n%s" % [Arena.map_name(Game.aim_map), r[0], "새 최고 기록!" if r[2] else "이 맵 최고 기록 %d개" % r[1]]
			_add_button("다시 하기", "retry", true)
			_add_button("연습장으로 (다른 맵 고르기)", "practice")
			_add_button("AI와 대결", "opponent")
			_add_button("처음 화면으로", "home")
		"records":
			_add_records()
			_add_button("뒤로", "back")
		"tutorial_done":
			_menu_title.text = "튜토리얼 끝!"
			_menu_sub.text = GameSettings.fill("이제 AI와 붙어 보세요. 처음엔 난이도 '쉬움'이 좋아요.\n조작이 헷갈리면 싸우는 중에 F1 을 누르세요.\n무기와 스킬은 처음 화면의 '내 캐릭터'에서 바꿀 수 있어요.")
			_add_button("AI와 대결", "opponent", true)
			_add_button("연습장", "practice")
			_add_button("튜토리얼 다시 하기", "retry")
			_add_button("처음 화면", "home")
		"opponent":
			_menu_title.text = "상대 고르기"
			_menu_sub.text = "AI 도 나와 같은 규칙(점수 %d점, 스킬 2개)으로 만들어져요" % CharacterBuild.POINTS
			_add_character_row()
			_add_difficulty_row()
			_add_squad_row()
			_add_rounds_row()
			_add_arena_row()
			_add_button("랜덤 상대", "vs_random", true)
			_add_button("정해진 상대 고르기", "presets")
			_add_button("거울 (내 캐릭터와 똑같은 상대)", "vs_mirror")
			_add_button("뒤로", "back")
		"presets":
			_menu_title.text = "정해진 상대"
			_menu_sub.text = "누구와 싸울까요?"
			for n in CharacterBuild.PRESET_ORDER:
				var b := CharacterBuild.preset(n)
				_add_button("%s   ·   %s" % [n, b.summary()], "vs_preset:" + n, false, 760)
			# 상대가 많아 화면보다 길다: 상대 버튼만 스크롤 칸에 옮겨 담는다
			var list := VBoxContainer.new()
			list.add_theme_constant_override("separation", 10)
			for row in _menu_buttons.get_children():
				if not row.is_queued_for_deletion():
					row.reparent(list, false)
			_menu_buttons.add_child(_scroll_box(list))
			_add_button("뒤로", "back")
	if kind in ["pause", "win", "lose", "tutorial_done", "boss_win", "boss_lose"] and not OS.has_feature("web"):
		_add_button("게임 종료", "quit")
	if kind == "start":
		_start.stagger(_menu_buttons)
	# 새 메뉴가 열릴 때만 움직인다 (같은 메뉴에서 칸을 바꿔 다시 그릴 땐 그대로)
	var anim := kind + home_group if kind == "start" else kind
	if anim != _anim_kind:
		var was_home := _anim_kind.begins_with("start")
		_anim_kind = anim
		_animate_menu(kind, was_home)
		# 큰 글자("라운드 승리" 등)가 남아 있으면 메뉴 뒤에 겹치지 않게 지운다
		if _big_tween and _big_tween.is_valid():
			_big_tween.kill()
		_big_label.modulate.a = 0.0
		_match_fx.clear()
		if _sub_tween and _sub_tween.is_valid():
			_sub_tween.kill()
		_big_sub.modulate.a = 0.0
	# 제목 색: 승리는 금빛, 패배는 산호빛 (먹선 테두리)
	var tc := UiStyle.TEXT
	if _menu_title.text.begins_with("승리"):
		tc = Color(1.0, 0.86, 0.42)
	elif _menu_title.text == "패배":
		tc = Color(1.0, 0.55, 0.48)
	_menu_title.add_theme_color_override("font_color", tc)
	_menu_title.add_theme_color_override("font_outline_color", UiStyle.INK_LINE)
	_overlay.visible = kind != "start"
	_map_backdrop.show_choice(_backdrop_map())
	(_overlay as Backdrop).photo = _map_backdrop.visible
	_home_button.visible = kind != "start"
	_fight.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = not Net.online   # 온라인 대결은 상대가 계속 움직이니 멈추지 않는다
	if kind == "pause":
		Audio.duck(true)


const DIFFICULTY_INFO := {
	"easy": "쉬움 · 느리게 휘두르고 잘 안 막아요. 처음 연습할 때",
	"normal": "보통 · 막고, 피하고, 버릇을 읽어요",
	"hard": "어려움 · 연습용 강적: 끝까지 보고 막아야 해요 (이기기 어려워요)",
}


## 내 캐릭터 고르기: 저장 칸 3개 (지금 쓰는 칸이 밝게, 빈 칸은 '+ 새로 만들기') + 고른 캐릭터 요약
func _add_character_row() -> void:
	var slots := CharacterBuild.load_all_slots()
	var now := str(CharacterBuild.active_slot()) if Game.test_player_build == null else ""
	var items := []
	for i in slots.size():
		var b: CharacterBuild = slots[i]
		var label := b.name if b else "+ 새로 만들기"
		if b == null and str(i) == now and _player:
			label = _player.build.name   # 빈 칸이지만 지금 기본 캐릭터로 싸우는 칸
		items.append([label, "slot_%d" % i, str(i)])
	_choice_row("내 캐릭터", items, now, 170)
	var info := Label.new()
	info.text = _player.build.summary() if _player else ""
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	_menu_buttons.add_child(info)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	_menu_buttons.add_child(gap)


## 어느 보스와 싸울까
func _add_boss_row() -> void:
	var items := []
	for k in BossBook.ORDER:
		items.append([BossBook.BOSSES[k].title, "boss_kind:" + k, k])
	_choice_row("보스", items, BossBook.chosen(), 150)


## 상대 고르기 화면: 몇 판으로 할까 (단판 / 3판 2선승 / 5판 3선승)
func _add_rounds_row() -> void:
	var items := []
	for n in [1, 2, 3]:
		items.append([Game.ROUND_NAMES[n], "wins_%d" % n, str(n)])
	_choice_row("경기", items, str(Game.wins_needed()), 128)


## 상대 고르기 화면: AI 몇 명과 싸울까 (1대1 / 1대2 / 1대3)
func _add_squad_row() -> void:
	var items := []
	for n in [1, 2, 3]:
		items.append([Game.SQUAD_NAMES[n], "squad_%d" % n, str(n)])
	_choice_row("인원", items, str(Game.squad_count()), 128)
	if Game.squad_count() > 1:
		_add_note("둘러싸고 함께 덤벼요 (붉은 화살표 = 화면 밖에서 오는 공격) · 한 명 쓰러뜨릴 때마다 체력 회복")


## 친구와 대결: 코드 넣는 칸 + 들어가기
func _add_room_row() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for it in [["1대1 방 만들기", "online_host"], ["2대2 방 만들기", "team_open"], ["보스전 방 만들기", "team_open_boss"]]:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(230, 46)
		b.add_theme_font_size_override("font_size", 18)
		b.set_meta("sfx", "ui_confirm")
		var c: String = it[1]
		b.pressed.connect(func(): menu_choice.emit(c))
		row.add_child(b)
	_menu_buttons.add_child(row)


## 2대2 대기방: 방 코드, 자리표(scripts/ui/team_lobby.gd), 방장이면 경기 설정과 시작 단추
func _team_lobby() -> void:
	var net := Net.link()
	var team := net.team
	var coop := team.coop()
	_menu_title.text = "보스전 대기방" if coop else "2대2 대기방"
	_menu_sub.text = ("친구에게 코드를 알려 주세요. 둘부터 넷까지 함께 싸워요" if coop else "친구에게 코드를 알려 주세요. 넷이 안 모여도 시작할 수 있어요") if team.is_host() else "방장이 시작하면 바로 경기로 가요"
	_add_room_code(true)
	var seats := TeamLobby.new()
	seats.setup(team)
	seats.choice.connect(func(c: String): menu_choice.emit(c))
	_menu_buttons.add_child(seats)
	_add_character_row()
	if team.is_host():
		_add_team_mode_row()
		_add_difficulty_row(false)
		var diff_row := _menu_buttons.get_child(-1)
		if coop:
			_add_boss_row()
			_join_row(diff_row)
			_add_note("보스의 체력은 사람 수에 맞춰져요  ·  쓰러진 친구 곁에 %d초 서 있으면 일으켜요  ·  모두 쓰러지면 져요" % int(BossMatch.SAVE_TIME))
		else:
			_add_rounds_row()
			_join_row(diff_row)   # 모드 줄이 늘어난 만큼 난이도와 경기는 한 줄에
			_add_arena_row()
	else:
		_add_note(TeamLobby.rules_text(net.settings))
		var rules := PartyRules.names(net.settings.get("rules", []))
		if rules != "":
			_add_note("변칙 규칙:  " + rules)
			_menu_buttons.get_child(-1).add_theme_color_override("font_color", UiStyle.GOLD)
	_add_net_status()
	if team.is_host():
		var empty := TeamNet.SEATS - team.humans()
		_add_button(("%d명이서 보스와 싸우기" % team.humans() if team.humans() > 1 else "혼자서 시작하기") if coop else "경기 시작" + ("  ·  빈자리 %d개는 AI" % empty if empty > 0 else ""), "team_start", true)
	_add_button("방 나가기", "team_leave")
	_menu_buttons.get_child(-1).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## 친구들과의 경기가 끝난 뒤: 방장이 다음을 고른다
func _add_team_again(again: String, lobby: String) -> void:
	if Net.link().team and Net.link().team.is_host():
		_add_button(again, "team_again", true)
		_add_button(lobby, "team_lobby")
	else:
		_add_note("방장이 다음을 고르면 같이 넘어가요")
	_add_button("방 나가기 (처음 화면)", "home")


## 2대2 모드: 쓰러뜨리기 / 점령전
func _add_team_mode_row() -> void:
	var items := []
	for m in Game.TEAM_MODES:
		items.append([Game.TEAM_MODES[m], "team_mode:" + m, m])
	_choice_row("모드", items, Game.team_mode(), 160)
	if Game.team_mode() == "boss":
		return
	_add_rules_row()
	if Game.team_mode() == "zone":
		_add_note("가운데 자리를 먼저 %d초 지키면 라운드 승리  ·  쓰러져도 %d초 뒤 다시 나와요" % [Conquest.need, Conquest.RESPAWN])


## 앞 줄 옆에: 지금 고른 변칙 규칙이 보이는 단추 (누르면 고르는 화면)
func _add_rules_row() -> void:
	var before := _menu_buttons.get_child(-1)
	var list := PartyRules.chosen()
	var label := "없음  ·  고르기"
	if list.size() == 1:
		label = PartyRules.title(list[0])
	elif list.size() > 1:
		label = "%s 외 %d개" % [PartyRules.title(list[0]), list.size() - 1]
	_choice_row("변칙 규칙", [[label, "rules_open", "on"]], "on" if not list.is_empty() else "", 210)
	_join_row(before)


## 변칙 규칙 화면을 어디서 열었나 (다 고르면 그리로 돌아간다)
var rules_from := "online"


func open_rules() -> void:
	rules_from = _menu_kind
	show_menu("rules")


const RULE_CARD := Vector2(300, 78)


## 변칙 규칙 고르기: 규칙마다 카드 하나 (켠 것은 산호색)
func _rules_menu() -> void:
	_menu_title.text = "변칙 규칙"
	_menu_sub.text = "켜고 싶은 규칙을 모두 고르세요. 이 방에 있는 모두에게 똑같이 적용돼요"
	var list := PartyRules.chosen()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for r in PartyRules.INFO:
		if r != "surprise":
			grid.add_child(_rule_card(r, r in list, RULE_CARD))
	_menu_buttons.add_child(grid)
	var wide := _rule_card("surprise", "surprise" in list, Vector2(RULE_CARD.x * 3 + 24, RULE_CARD.y))
	wide.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_buttons.add_child(wide)
	_add_button("다 골랐어요", "rules_done", true)
	if not list.is_empty():
		_add_button("모두 끄기", "rules_clear")


func _rule_card(rule: String, picked: bool, card: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = card
	b.toggle_mode = true
	b.button_pressed = picked
	b.set_meta("sfx", "ui_click")
	b.pressed.connect(func(): menu_choice.emit("rule:" + rule))
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	for it in [[PartyRules.title(rule), 21, Color.WHITE if picked else UiStyle.GOLD], [PartyRules.INFO[rule][1], 15, Color(1, 1, 1, 0.95 if picked else 0.75)]]:
		var l := Label.new()
		l.text = it[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", it[1])
		l.add_theme_color_override("font_color", it[2])
		box.add_child(l)
	return b


## 방금 넣은 줄을 앞 줄 옆에 붙인다
func _join_row(before: Node) -> void:
	var row := _menu_buttons.get_child(-1)
	for c in row.get_children():
		c.reparent(before)
	_menu_buttons.remove_child(row)
	row.queue_free()


func _add_join_row() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var edit := LineEdit.new()
	edit.placeholder_text = "방 코드 %d자리" % NetRoom.CODE_LEN
	edit.max_length = NetRoom.CODE_LEN + 2
	edit.custom_minimum_size = Vector2(200, 46)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_font_size_override("font_size", 22)
	edit.text_changed.connect(func(t: String):
		var up := t.to_upper()
		if up != t:
			var c := edit.caret_column
			edit.text = up
			edit.caret_column = c)
	var b := Button.new()
	b.text = "코드로 들어가기"
	b.custom_minimum_size = Vector2(152, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.set_meta("sfx", "ui_confirm")
	var go := func(_t = ""): menu_choice.emit("online_join:" + edit.text)
	b.pressed.connect(go)
	edit.text_submitted.connect(go)
	row.add_child(edit)
	row.add_child(b)
	_menu_buttons.add_child(row)


## 메뉴 안의 작은 제목 (구역 나누기)
func _add_section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", UiStyle.SKY)
	_menu_buttons.add_child(l)


## 빠른 대전 찾는 화면: 지난 시간과 지금 어디까지 찾는지. 오래 걸리면 사람이 적을 때 할 일을 알려 준다
func _add_search_info() -> void:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiStyle.display())
	l.add_theme_font_size_override("font_size", 64)
	l.add_theme_color_override("font_color", UiStyle.GOLD)
	var how := Label.new()
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size = Vector2(620, 0)
	how.add_theme_font_size_override("font_size", 17)
	how.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	var net := Net.link()
	var update := func():
		if not is_instance_valid(l) or not net.in_quick():
			return
		var t := net.search_time()
		l.text = _clock(t)
		var text := search_phase(t, Rank.rating())
		if t >= 45.0:
			text += "\n\n지금은 접속한 사람이 적은 것 같아요. 'AI와 연습'을 하며 기다리면 찾는 즉시 데려가요.\n친구에게 같이 하자고 하면 방 코드로 바로 할 수 있어요."
		how.text = text
	update.call()
	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(update)
	l.add_child(timer)
	_menu_buttons.add_child(l)
	var c := CenterContainer.new()
	c.add_child(how)
	_menu_buttons.add_child(c)


## 지금 찾는 범위 (NetRoom 이 넓혀 가는 대로)
static func search_phase(t: float, rating: int) -> String:
	var b := Rank.band(rating)
	if t < NetRoom.WIDEN_NEAR or b == 0:
		if t >= NetRoom.WIDEN_ALL:
			return "모든 등급에서 찾는 중"
		return "같은 등급(%s)에서 찾는 중" % Rank.BAND_NAMES[b]
	if t < NetRoom.WIDEN_ALL:
		return "%s ~ %s 에서 찾는 중" % [Rank.BAND_NAMES[b - 1], Rank.BAND_NAMES[b]]
	return "모든 등급에서 찾는 중"


static func _clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


## 빠른 대전 결과: 점수 변화 한 줄 (+ 등급이 바뀌었으면 알림)
func _add_rank_change(rk: Dictionary) -> void:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	var d := int(rk.delta)
	var after := int(rk.after)
	l.text = "점수 %d → %d  (%+d)   ·   %s" % [int(rk.before), after, d, Rank.band_name(after)]
	if rk.get("band_up", false):
		l.text += "  승급!"
	elif rk.get("band_down", false):
		l.text += "  강등"
	l.add_theme_color_override("font_color", Rank.BAND_COLORS[Rank.band(after)] if d >= 0 else Color(1.0, 0.6, 0.55))
	_menu_buttons.add_child(l)


## 방 코드 크게 + 복사 버튼 (코드는 소개 서버 사정으로 바뀔 수 있어 상태가 바뀔 때마다 다시 쓴다)
## compact: 대기방처럼 줄이 많은 화면에서는 작은 글자로, 복사 단추를 옆에 둔다
func _add_room_code(compact := false) -> void:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiStyle.display())
	l.add_theme_font_size_override("font_size", 56 if compact else 84)
	l.add_theme_color_override("font_color", UiStyle.GOLD)
	var net := Net.link()
	var show := func(_t := ""):
		if is_instance_valid(l):
			l.text = " ".join(net.room_code.split("")) if net.room_code != "" else "· · ·"
	show.call()
	net.status_changed.connect(show)
	l.tree_exiting.connect(func(): net.status_changed.disconnect(show))
	var b := Button.new()
	b.text = "코드 복사"
	b.custom_minimum_size = Vector2(200, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.set_meta("sfx", "ui_click")
	b.pressed.connect(func():
		DisplayServer.clipboard_set(net.room_code)
		show_event("복사했어요: " + net.room_code, Color(0.7, 0.95, 1.0))
		b.text = "복사했어요!")
	if compact:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 26)
		row.add_child(l)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		_menu_buttons.add_child(row)
		return
	_menu_buttons.add_child(l)
	var c := CenterContainer.new()
	c.add_child(b)
	_menu_buttons.add_child(c)


## 연결 진행 상황 한 줄 (Net.status)
func _add_net_status() -> void:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", UiStyle.SKY)
	var net := Net.link()
	var show := func(t: String):
		if is_instance_valid(l):
			l.text = t
	show.call(net.status if not net.online else "")
	net.status_changed.connect(show)
	l.tree_exiting.connect(func(): net.status_changed.disconnect(show))
	var c := CenterContainer.new()
	c.add_child(l)
	_menu_buttons.add_child(c)


## 일시정지 화면: "3판 2선승 · 2 라운드 · 1 : 0"
func match_line() -> String:
	var need := Game.wins_needed()
	if Net.online and _mode == "boss":
		return "친구와 " + str(BossBook.of(BossBook.current()).title) + " 보스전 중  ·  핑 %dms" % int(Net.link().ping_ms)
	if Net.online:
		var head := ("2대2 대결 중" if Net.link().team else "친구와 대결 중") + "  ·  핑 %dms" % int(Net.link().ping_ms)
		if not PartyRules.active.is_empty():
			head = "변칙 규칙:  " + PartyRules.names(PartyRules.active) + "\n" + head
		if need <= 1:
			return head + "  ·  단판"
		return head + "  ·  %s  ·  %d 라운드  ·  %d : %d" % [Game.ROUND_NAMES[need], Game.match_round, Game.match_wins[0], Game.match_wins[1]]
	var head2 := "AI와 대결 중" if Game.squad_count() <= 1 else "AI와 대결 중 (%s)" % Game.SQUAD_NAMES[Game.squad_count()]
	if need <= 1:
		return head2 + "  ·  단판"
	return head2 + "  ·  %s  ·  %d 라운드  ·  %d : %d" % [Game.ROUND_NAMES[need], Game.match_round, Game.match_wins[0], Game.match_wins[1]]


func _score_text() -> String:
	if Game.wins_needed() <= 1:
		return ""
	return "\n경기 결과  %d : %d" % [Game.match_wins[0], Game.match_wins[1]]


## 메뉴 뒤에 보여 줄 맵 사진 (맵을 고르는 화면과 거기서 이어지는 화면만. "" = 뒤 경기장 그대로)
func _backdrop_map() -> String:
	if not _menu_kind in ["opponent", "presets", "online", "online_wait", "rules", "team_lobby"]:
		return ""
	var team = Net.link().team
	if team == null:
		return Game.get_map_choice()
	if team.coop():
		return ""   # 보스전은 맵을 고르지 않는다
	if team.is_host():
		return Game.get_map_choice()
	var m := str(Net.link().settings.get("map", "a"))   # 손님: 방장이 고른 맵
	return m if Arena.MAPS.has(m) or m == "random" else "a"


## 상대 고르기 화면: 맵 고르기 (고른 것이 밝게). 맵마다 지형과 테마가 한 벌로 정해져 있다
func _add_arena_row() -> void:
	var items := []
	for m in Arena.MAP_ORDER:
		items.append([Arena.map_name(m), "map_" + m, m])
	items.append(["랜덤", "map_random", "random"])
	_choice_row("맵", items, Game.get_map_choice(), 128)
	_choice_row("판 변화", [["라운드마다 새로", "mix_on", "on"], ["늘 같게", "mix_off", "off"]], Game.get_mix_choice(), 170)


## [글자, 고르면 보낼 것, 값] 버튼 줄. now 와 값이 같은 버튼이 밝다.
func _choice_row(title: String, items: Array, now: String, width: int) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var head := Label.new()
	head.text = title
	head.add_theme_font_override("font", UiStyle.body(800))
	head.add_theme_font_size_override("font_size", 17)
	head.add_theme_color_override("font_color", UiStyle.GOLD)
	head.custom_minimum_size = Vector2(80, 0)
	row.add_child(head)
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(width, 40)
		b.add_theme_font_size_override("font_size", 17)
		b.toggle_mode = true
		b.button_pressed = it[2] == now   # 고른 것은 산호색 판 (공통 모양의 '눌린' 판)
		var choice: String = it[1]
		b.pressed.connect(func(): menu_choice.emit(choice))
		b.set_meta("sfx", "ui_click")
		row.add_child(b)
	_menu_buttons.add_child(row)


## 상대 고르기 화면 맨 위: 쉬움 / 보통 / 어려움 (고른 것이 밝게)
func _add_difficulty_row(with_info := true) -> void:
	var now := Game.ai_difficulty()
	var items := []
	for d in ["easy", "normal", "hard"]:
		items.append([Duelist.DIFFICULTY_NAMES[d], "diff_" + d, d])
	_choice_row("난이도", items, now, 88)
	if not with_info:
		return
	var info := Label.new()
	info.text = DIFFICULTY_INFO[now]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", Color(0.86, 0.9, 1.0))
	_menu_buttons.add_child(info)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	_menu_buttons.add_child(gap)


# ---------------- 결과 화면, 전적 ----------------

## 이번 판 결과 (Game 이 대결이 끝날 때 채운다): {"stats", "time", "record"}
var result := {}


## 결과 화면 가운데: 이번 판 숫자들 + 이 무기 전적 한 줄
func _add_result_panel(won: bool) -> void:
	if result.is_empty():
		return
	var st: Dictionary = result.stats
	# 이번 판 숫자: 먹선 테두리 카드 여섯 장 (큰 숫자 + 작은 이름)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var accent := UiStyle.GOLD if won else UiStyle.FOE
	var rows := [
		["걸린 시간", Records.clock(float(result.time))], ["준 피해", str(st.dealt)],
		["받은 피해", str(st.taken)], ["최고 연속기", "%d연속" % st.combo],
		["완벽 막기", "%d번" % st.perfect], ["피하기", "%d번" % st.dodged],
	]
	for r in rows:
		grid.add_child(_stat_tile(r[0], r[1], accent))
	var center := CenterContainer.new()
	center.add_child(grid)
	_menu_buttons.add_child(center)
	var rec: Dictionary = result.get("record", {})
	if not rec.is_empty():
		var parts := ["%s 전적  %s" % [Weapons.display_name(_player.weapon) if _player else "", Records.line(rec.weapon)]]
		if not (rec.get("char", []) as Array).is_empty() and _player:
			parts.push_front("%s  %s" % [_player.build.name, Records.line(rec.char)])
		if won and int(rec.streak) >= 2:
			parts.append("%d연승!" % rec.streak)
		if int(rec.get("squad", 1)) > 1:
			parts.append("%s 전적  %s" % [Game.SQUAD_NAMES.get(int(rec.squad), ""), Records.line(rec.squad_rec)])
		if won and rec.new_fastest:
			parts.append("가장 빨리 이겼어요! %s" % Records.clock(float(rec.fastest)))
		var l := Label.new()
		l.text = "   ·   ".join(parts)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if won else Color(1, 1, 1, 0.85))
		_menu_buttons.add_child(l)
	if result.has("mastery"):
		_menu_buttons.add_child(_mastery_line(result.mastery))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	_menu_buttons.add_child(gap)


## 결과 화면: 무기 숙련도가 얼마나 찼나, 이번에 열린 색
func _mastery_line(m: Dictionary) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.add_child(MasteryRow.level_box(m.weapon, int(m.xp), true))
	var gain := Label.new()
	gain.text = "+%d" % m.gain
	gain.add_theme_font_size_override("font_size", 17)
	gain.add_theme_color_override("font_color", UiStyle.GOLD)
	row.add_child(gain)
	col.add_child(row)
	if m.up:
		var names := []
		for o in m.opened:
			names.append("%s '%s'" % [WeaponMastery.KIND_NAMES[o[0]], WeaponMastery.COLORS[o[1]].name])
		var l := Label.new()
		l.text = "숙련도 %d!  %s 색이 열렸어요. 캐릭터 만들기에서 고르세요" % [m.level, ", ".join(names)]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", UiStyle.GOLD)
		col.add_child(l)
	return col


## 결과 카드 한 장: 남색 판 + 먹색 그림자 + 위쪽 색 띠
func _stat_tile(title: String, value: String, accent: Color) -> Control:
	var card := PanelContainer.new()
	var sb := UiStyle.panel_box(Color(UiStyle.NAVY_DEEP, 0.9), accent, 0, 6, 10)
	sb.border_width_top = 4
	sb.shadow_color = Color(UiStyle.INK_LINE, 0.7)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(3, 4)
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(118, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	var v := Label.new()
	v.text = value
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_theme_font_override("font", UiStyle.display())
	v.add_theme_font_size_override("font_size", 28)
	v.add_theme_color_override("font_outline_color", UiStyle.INK_LINE)
	v.add_theme_constant_override("outline_size", 6)
	col.add_child(v)
	var k := Label.new()
	k.text = title
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.add_theme_font_size_override("font_size", 14)
	k.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	k.add_theme_constant_override("outline_size", 0)
	col.add_child(k)
	return card


func _add_note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	_menu_buttons.add_child(l)
	_menu_buttons.move_child(l, _menu_buttons.get_child_count() - 1)


## 전적 화면: 무기별 승률 막대 + 난이도별 + 연승·가장 빠른 승리
func _add_records() -> void:
	var r := Records.load_all()
	var t := Records.totals(r)
	_menu_title.text = "전적"
	_menu_sub.text = "모두 %d승 %d패   ·   지금 %d연승   ·   가장 긴 연승 %d" % [t.x, t.y, r.streak, r.best_streak]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	var slots := CharacterBuild.load_all_slots()
	var any_char := false
	for i in slots.size():
		if slots[i]:
			any_char = true
			_record_row(grid, "%s · %s" % [slots[i].name, Weapons.display_name(slots[i].weapon)], r.chars.get(str(i), [0, 0]))
	if any_char:
		for i in 3:
			var gap0 := Control.new()
			gap0.custom_minimum_size = Vector2(0, 10)
			grid.add_child(gap0)
	for w in Weapons.ORDER:
		_record_row(grid, "%s  (숙련도 %d)" % [Weapons.display_name(w), WeaponMastery.level(w)], r.weapons.get(w, [0, 0]))
	for i in 3:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 10)
		grid.add_child(gap)
	for d in ["easy", "normal", "hard"]:
		var name: String = Duelist.DIFFICULTY_NAMES[d]
		var fast := float(r.fastest.get(d, 0.0))
		if fast > 0.0:
			name += "  (최단 %s)" % Records.clock(fast)
		_record_row(grid, name, r.diffs.get(d, [0, 0]))
	for n in [2, 3]:
		if r.squads.has(str(n)):
			_record_row(grid, Game.SQUAD_NAMES[n], r.squads[str(n)])
	# 특수 스킬: 들고 싸운 판이 많은 것부터 6개까지
	var played: Array = []
	for sk in r.skills:
		if CharacterBuild.SKILLS.has(sk):
			played.append(sk)
	played.sort_custom(func(a, b): return int(r.skills[a][0]) + int(r.skills[a][1]) > int(r.skills[b][0]) + int(r.skills[b][1]))
	if not played.is_empty():
		for i in 3:
			var gap2 := Control.new()
			gap2.custom_minimum_size = Vector2(0, 10)
			grid.add_child(gap2)
		for sk in played.slice(0, 6):
			_record_row(grid, "스킬 · " + str(CharacterBuild.SKILLS[sk].name), r.skills[sk])
	_menu_buttons.add_child(_scroll_box(grid))


## 화면보다 길어질 수 있는 목록을 담는 칸: 넘치면 마우스 휠이나 오른쪽 막대로 내려 본다.
## 제목과 아래 버튼은 늘 화면 안에 남는다.
const SCROLL_REST := 340.0   # 제목·설명·뒤로 버튼·위아래 여백이 쓰는 높이

func _scroll_box(content: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 20)   # 막대가 글자에 붙지 않게
	pad.add_child(content)
	sc.add_child(pad)
	var fit := func() -> void:
		sc.custom_minimum_size.y = minf(pad.get_combined_minimum_size().y, get_viewport().get_visible_rect().size.y - SCROLL_REST)
	pad.minimum_size_changed.connect(fit)
	sc.ready.connect(fit)
	get_viewport().size_changed.connect(fit)
	sc.tree_exiting.connect(func(): get_viewport().size_changed.disconnect(fit))
	return sc


func _record_row(grid: GridContainer, title: String, rec: Array) -> void:
	var k := Label.new()
	k.text = title
	k.add_theme_font_size_override("font_size", 17)
	k.custom_minimum_size = Vector2(190, 0)
	grid.add_child(k)
	var games := int(rec[0]) + int(rec[1])
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = float(rec[0]) / games if games > 0 else 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(220, 12)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.8, 0.4)
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	grid.add_child(bar)
	var v := Label.new()
	v.text = Records.line(rec)
	v.add_theme_font_size_override("font_size", 17)
	v.add_theme_color_override("font_color", Color(1, 1, 1, 0.9 if games > 0 else 0.45))
	v.custom_minimum_size = Vector2(150, 0)
	grid.add_child(v)


# ---------------- 끝내기 연출 ----------------

var _bars: Array[ColorRect] = []
var _cine_hid: Array[CanvasItem] = []   # 연출하는 동안 숨긴 것 (끝나면 이것만 되돌린다)


## 결정타 연출: 위아래 검은 띠가 들어오고, 싸울 때 쓰던 막대와 조준점은 숨긴다
func cinematic(on: bool) -> void:
	var view := get_viewport().get_visible_rect().size
	if on and _bars.is_empty():
		for i in 2:
			var b := ColorRect.new()
			b.color = Color(0, 0, 0)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.position = Vector2(0, 0.0 if i == 0 else view.y)
			b.size = Vector2(view.x, 0)
			_root.add_child(b)
			_root.move_child(b, _big_label.get_index())
			_bars.append(b)
	if on:
		for c in _root.get_children():
			if c == _big_label or c == _big_sub or c == _overlay or (c is ColorRect and c in _bars) or c == _vignette or c == _flash_rect or c == _match_fx:
				continue
			if c is CanvasItem and c.visible:
				c.visible = false
				_cine_hid.append(c)
	else:
		# 원래 보이던 것만 되돌린다. 처음 화면이나 투명한 불러오는 화면까지 켜면 마우스를 가로막는다
		for c in _cine_hid:
			if is_instance_valid(c):
				c.visible = c != _fight or _menu_kind == ""   # 그사이 메뉴를 열었으면 경기 화면은 숨긴 채로
		_cine_hid.clear()
	var h := view.y * 0.1 if on else 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_speed_scale(1.0 / maxf(Engine.time_scale, 0.05))   # 느린 화면에서도 제 빠르기로
	for i in _bars.size():
		tw.tween_property(_bars[i], "size:y", h, 0.35)
		if i == 1:
			tw.tween_property(_bars[i], "position:y", view.y - h, 0.35)


var _flash_rect: ColorRect


## 화면이 번쩍 (결정타)
func flash(color: Color, seconds: float) -> void:
	if _flash_rect == null:
		_flash_rect = ColorRect.new()
		_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_flash_rect)
		_root.move_child(_flash_rect, _overlay.get_index())
	_flash_rect.color = color
	_flash_rect.modulate.a = 1.0
	var tw := create_tween()
	tw.set_speed_scale(1.0 / maxf(Engine.time_scale, 0.05))
	tw.tween_property(_flash_rect, "modulate:a", 0.0, seconds)


## 잠깐 화면을 검게 가린다 (그 사이 효과를 미리 그려 둠).
## 짧은 가림막(cover)이 아직 화면을 덮고 있나
func is_covered() -> bool:
	return is_instance_valid(_cover_rect) and _cover_rect.modulate.a > 0.05


var _cover_rect: ColorRect


func cover(seconds: float) -> void:
	var rect := ColorRect.new()
	rect.color = Color(0.03, 0.04, 0.06)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rect)
	_cover_rect = rect
	var tw := rect.create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(rect, "modulate:a", 0.0, 0.2)
	tw.tween_callback(rect.queue_free)


## 처음 화면을 켜고 끈다. 켜면 버튼 줄을 처음 화면 왼쪽으로 옮기고,
## 잠시 뒤(경기장 준비가 끝난 뒤) 뒤에 가려진 경기장은 그리지 않는다 (컴퓨터 힘 아끼기)
var _anim_kind := ""


func _animate_menu(kind: String, was_home := false) -> void:
	var rows := _menu_buttons.get_children()
	if kind == "start":
		MenuMotion.buttons_in(self, rows, 70.0)
		if not was_home:
			_start.intro()   # 묶음만 드나들 땐 로고와 캐릭터는 그대로
		return
	if not _overlay.visible:
		MenuMotion.fade_in(self, _overlay)
	MenuMotion.pop_in(self, _menu_title, 1.2)
	MenuMotion.buttons_in(self, [_menu_sub] + rows, 0.0)


func _use_start(on: bool) -> void:
	var holder: Node = _start.button_holder if on else _menu_box
	if _menu_buttons.get_parent() != holder:
		_menu_buttons.reparent(holder, false)
		if not on:
			_menu_box.move_child(_menu_buttons, -1)
	_start.visible = on
	if not on:
		get_viewport().disable_3d = false
		return
	get_tree().create_timer(0.7, true).timeout.connect(func():
		if is_instance_valid(_start) and _start.visible:
			get_viewport().disable_3d = true)


## 메뉴에서 '뒤로'
func go_back() -> void:
	show_menu("opponent" if _menu_kind == "presets" else menu_return)


## 캐릭터 만들기 화면을 어느 메뉴에서 열었나 (닫으면 그리로 돌아간다)
var editor_from := "start"


func menu_kind() -> String:
	return _menu_kind


## 캐릭터 만들기 화면을 연다. slot: 고칠 저장 칸 (-1 이면 지금 쓰는 칸)
func open_build_editor(b: CharacterBuild, slot := -1) -> void:
	_anim_kind = ""
	editor_from = _menu_kind if _menu_kind != "" else menu_return
	_overlay.visible = false
	_fight.visible = false
	_use_start(false)
	_menu_kind = "build"
	_editor = BUILD_EDITOR.new()
	_editor.setup(b, slot)
	_editor.can_try = not (Net.online or Net.link().in_room() or Net.link().team)
	_editor.finished.connect(_on_editor_finished)
	_root.add_child(_editor)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = not Net.online   # 온라인 대결은 상대가 계속 움직이니 멈추지 않는다


## 설정 화면을 연다 (시작 화면, 일시정지 메뉴에서)
func open_settings() -> void:
	_overlay.visible = false
	_fight.visible = false
	_menu_kind = "settings"
	_settings = SETTINGS_MENU.new()
	_settings.closed.connect(_on_settings_closed)
	_root.add_child(_settings)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = not Net.online   # 온라인 대결은 상대가 계속 움직이니 멈추지 않는다


## 닉네임 정하기 창 (처음 화면 위에 띄운다). first: 처음 켰을 때 (취소 없음)
func open_nickname(first := false) -> void:
	if _nick_dialog:
		return
	_nick_dialog = NICK_DIALOG.new()
	_nick_dialog.first = first
	_nick_dialog.closed.connect(_on_nickname_closed)
	_root.add_child(_nick_dialog)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_nickname_closed(_saved: bool) -> void:
	_nick_dialog.queue_free()
	_nick_dialog = null
	refresh_nickname()


## 닉네임이 바뀌면 처음 화면과 경기 화면 내 이름을 새로 쓴다
func refresh_nickname() -> void:
	var n := PlayerProfile.display()
	_start.set_nick(n)
	_my_name.text = n
	_board.me = n
	_board.queue_redraw()


func _on_settings_closed() -> void:
	_settings.queue_free()
	_settings = null
	refresh_keys()
	show_menu(menu_return)


## 튜토리얼 안내판처럼 화면에 붙는 것 (메뉴보다 아래에 깔린다)
func add_panel(c: Control) -> void:
	_root.add_child(c)
	_root.move_child(c, _overlay.get_index())


## 키를 바꾼 뒤 조작법과 스킬 칸의 키 이름을 새로 쓴다
func refresh_keys() -> void:
	get_tree().call_group("key_labels", "refresh_keys")
	_help.text = GameSettings.fill(HELP_TEXT)
	if _help2:
		_help2.text = GameSettings.fill(HELP2_TEXT)
	_help_baked.refresh()
	if _player:
		set_player_slots()


func _on_editor_finished(saved: bool) -> void:
	var to_practice: bool = saved and _editor.to_practice
	_editor.queue_free()
	_editor = null
	_overlay.visible = true
	menu_choice.emit("build_try" if to_practice else ("build_saved" if saved else "build_cancel"))


func hide_menu() -> void:
	_anim_kind = ""
	_overlay.visible = false
	_map_backdrop.show_choice("")
	_fight.visible = true
	_use_start(false)
	_menu_kind = ""
	_forget_away()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	Audio.duck(false)


func set_mode(m: String) -> void:
	_mode = m
	_enemy_box.visible = m == "duel"
	_enemy_stamina.visible = m == "duel"
	_hp_box.visible = m in ["duel", "tutorial", "boss"]
	_stats_panel.visible = m in ["practice", "aim"]
	_update_help()


## 조작법 판을 펴 두나 (모드마다, 게임을 끄기 전까지 기억). 연습장은 펴고, 대결은 접어 둔다
static var help_open := {"practice": true, "duel": false}


func _update_help() -> void:
	var open: bool = help_open.get(_mode, false)
	_help.visible = _mode != "tutorial" and open   # 튜토리얼은 단계마다 필요한 조작만 보여 준다
	_help_panel.visible = _help.visible
	_help_chip.visible = _mode != "tutorial" and not open
	if _party_box:
		_party_box.visible = not _help.visible   # 조작법 판이 같은 자리에 펼쳐진다


func toggle_help() -> void:
	help_open[_mode] = not help_open.get(_mode, false)
	_update_help()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if _nick_dialog:
			_nick_dialog.cancel_dialog()
		elif _menu_kind == "build" and _editor:
			_on_editor_finished(false)
		elif _menu_kind == "settings" and _settings:
			_settings.close_menu()
		elif _menu_kind == "start":
			if home_group != "":
				open_home_group("")
			else:
				open_settings()   # 처음 화면에서 Esc = 설정 (오른쪽 위 버튼과 같음)
		elif _menu_kind in ["opponent", "presets", "records", "boss"]:
			go_back()
		elif _menu_kind == "rules":
			menu_choice.emit("rules_done")
		elif _menu_kind in ["online", "online_wait", "online_search"]:
			menu_choice.emit("online_cancel" if _menu_kind in ["online_wait", "online_search"] else "back")
		elif _menu_kind == "pause":
			hide_menu()
		elif _menu_kind == "":
			show_menu("pause")
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1 and _menu_kind == "":
		toggle_help()
	elif _away and event is InputEventMouseButton and event.pressed:
		_come_back()
		get_viewport().set_input_as_handled()   # 돌아오려고 누른 클릭이 공격이 되지 않게
	elif event is InputEventMouseButton and event.pressed and not _overlay.visible \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## 창을 벗어나면(알트탭) 메뉴를 띄우지 않고 조용히 멈춰 두었다가, 돌아오면 바로 이어서 한다.
## 메뉴가 열려 있을 땐(처음 화면, 설정, 캐릭터 만들기 등) 아무것도 바꾸지 않는다. 온라인 대결은 멈추지 않는다.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_go_away()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _away:
		if OS.has_feature("web"):
			_away_hint.visible = true   # 브라우저는 화면을 눌러야만 마우스를 다시 잡을 수 있다
		else:
			_come_back()


func _go_away() -> void:
	if _away or _away_hint == null or _menu_kind != "" or _overlay.visible:
		return
	_away = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not Net.online:
		get_tree().paused = true
		Audio.duck(true)


func _come_back() -> void:
	_forget_away()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	Audio.duck(false)


func _forget_away() -> void:
	_away = false
	_away_hint.visible = false


## 필살기 게이지
func set_gauge(value: float, max_value: float) -> void:
	_ult.ratio = clampf(value / maxf(max_value, 1.0), 0.0, 1.0)
	_gauge_ready = value >= max_value
	_ult.key = GameSettings.key_label("special")
	if _player:
		var sp: Dictionary = Weapons.get_weapon(_player.weapon).special
		_gauge_label.text = "필살기  %s" % sp.name


func set_ammo(value: int, max_value: int) -> void:
	_ammo_label.visible = max_value > 0
	_ammo_label.text = "%s  %s" % [_ammo_name, "◆".repeat(value) + "◇".repeat(maxi(max_value - value, 0))]
	if value <= 0 and _player and Weapons.reload_time(_player.weapon) > 0.0:
		_ammo_label.text += "   장전 중…"
	_ammo_label.modulate = Color(1, 1, 1) if value > 0 else Color(1.0, 0.5, 0.4)


func set_stamina(value: float, max_value: float) -> void:
	_stamina_bar.set_value(value, max_value)


func set_player_hp(value: int, max_value: int) -> void:
	_hp_bar.set_value(value, max_value)
	_hp_num.text = str(maxi(value, 0))
	_hp_max.text = "/%d" % max_value
	_low_hp = value > 0 and value <= max_value * 0.3


func set_enemy_hp(value: int, max_value: int) -> void:
	var prev := int(roundf(_enemy_bar.value))
	_enemy_bar.set_value(value, max_value)
	if value < prev:
		_enemy_dmg_sum = (_enemy_dmg_sum if _enemy_dmg_t > 0.0 else 0) + (prev - value)
		_enemy_dmg_t = 1.3
		_enemy_dmg.text = "-%d" % _enemy_dmg_sum
		var bar := _enemy_bar
		var r := clampf(float(value) / maxf(max_value, 1.0), 0.0, 1.0)
		# 거울 막대: 비율 r 인 곳 (오른쪽에서 왼쪽으로 줄어듦)
		var x := bar.position.x + lerpf(bar.size.x - bar.size.y * bar.skew, 0.0, r)
		_enemy_dmg.position = Vector2(x - 45.0, bar.position.y - 6.0)
		_enemy_dmg.scale = Vector2(1.3, 1.3)
		_enemy_dmg.pivot_offset = _enemy_dmg.size / 2.0
		_enemy_dmg.modulate.a = 1.0


func set_enemy_stamina(value: float, max_value: float) -> void:
	_enemy_stamina.set_value(value, max_value)


## 점수판: 이긴 라운드 수 (wins = [나, 상대]), need = 이겨야 하는 수, round_no = 지금 몇 라운드
func set_match(wins: Array, need: int, round_no: int) -> void:
	_board.wins = wins.duplicate()
	_board.need = need
	_board.round_no = round_no
	_board.queue_redraw()


var _enemy_title := "결투사"


## 상대 이름과 스킬을 위에 보여준다. nick: 친구와 대결할 때 상대 닉네임 (AI 는 "")
func set_enemy(b: CharacterBuild, nick := "") -> void:
	_enemy_title = nick if nick != "" else b.name
	var sk := []
	for s in b.skills:
		sk.append(CharacterBuild.SKILLS[s].name)
	# AI: 난이도 · 무기 · 스킬,  친구: 캐릭터 이름 · 무기 · 스킬
	var head: String = b.name if nick != "" else Duelist.DIFFICULTY_NAMES.get(Game.ai_difficulty(), "")
	var weapon_name := Weapons.display_name(b.weapon)
	_enemy_name.text = ("" if head == weapon_name else head + "   ·   ") + weapon_name + ("   ·   " + ", ".join(sk) if not sk.is_empty() else "")
	_board.foe = _enemy_title
	_board.queue_redraw()
	_enemy_bar.set_value_now(PartyRules.max_hp(b), PartyRules.max_hp(b))
	_enemy_stamina.set_value_now(b.max_stamina(), b.max_stamina())


## 대결 상대: 방향 표시에 상대 공격/막기를 보여 준다
func set_opponent(d: Duelist) -> void:
	_dir_ind.opponent = d
	_enemy_gauge.set_value_now(0, 100)
	_enemy_bar.set_value_now(d.hp, d.max_hp)
	focus = d
	d.gauge_changed.connect(_on_focus_gauge.bind(d))


func _on_focus_gauge(v: float, m: float, d: Duelist) -> void:
	if d == focus:
		_enemy_gauge.set_value(v, m)


# ---------------- 1대2 · 1대3 ----------------

## 위 큰 체력 막대가 보여 주는 상대 (여럿이면 조준점 가까운 상대로 바뀐다)
var focus: Duelist
var _squad_strip: SquadStrip


## 여럿과 싸울 때: 상대마다 작은 카드와 화면 밖 공격 화살표 (scripts/ui/squad_strip.gd)
func set_squad(list: Array, squad: SquadDirector) -> void:
	_squad_strip = SquadStrip.new()
	_squad_strip.members = list
	_squad_strip.squad = squad
	_squad_strip.focus = focus
	_squad_strip.camera = _player.camera if _player else null
	_fight.add_child(_squad_strip)
	_fight.move_child(_squad_strip, 0)
	_enemy_title = "AI %d명" % list.size()
	_board.foe = _enemy_title
	_board.queue_redraw()
	for d in list:
		if d != focus:
			d.gauge_changed.connect(_on_focus_gauge.bind(d))


## 큰 체력 막대·기력·필살기 게이지를 이 상대로 바꾼다
func set_focus(d: Duelist) -> void:
	focus = d
	set_enemy(d.build, str(d.get_meta("title", "")))
	_enemy_bar.set_value_now(d.hp, d.max_hp)
	_enemy_dmg_t = 0.0
	_enemy_dmg.modulate.a = 0.0
	_enemy_stamina.set_value_now(d.stamina, d.max_stamina)
	_enemy_gauge.set_value_now(d.gauge, Weapons.GAUGE_MAX)
	if _squad_strip:
		_squad_strip.focus = d
		_enemy_title = "상대 팀" if _squad_strip is TeamStrip else "AI %d명" % _squad_strip.members.size()
		_board.foe = _enemy_title
		_board.queue_redraw()


## 2대2: 상대 둘과 우리 편의 카드, 머리 위 이름표 (scripts/ui/team_strip.gd)
func set_team(foes: Array, mate: Duelist) -> void:
	var strip := TeamStrip.new()
	strip.members = foes
	_board.me = "우리 팀"
	strip.mate = mate
	strip.me = _player
	_squad_strip = strip
	_fight.add_child(strip)
	_fight.move_child(strip, 0)
	for d in foes:
		if d != focus:
			d.gauge_changed.connect(_on_focus_gauge.bind(d))


## 함께 하는 보스전: 친구 카드와 쓰러진 친구 표시 (scripts/ui/boss_party.gd)
func set_boss_party(friends: Array, link: BossMatch) -> void:
	var strip := BossParty.new()
	strip.members = friends
	strip.link = link
	strip.me = _player
	_fight.add_child(strip)
	_fight.move_child(strip, 0)


## 점령전: 지킨 시간 막대와 자리 표시 (scripts/ui/conquest_strip.gd). 상대 무기 글 자리에 카드를 올려 붙인다
func set_conquest(c: Conquest) -> void:
	var strip := ConquestStrip.new()
	strip.rule = c
	_fight.add_child(strip)
	_fight.move_child(strip, 0)
	_enemy_name.visible = false
	var ts := _squad_strip as TeamStrip
	ts.conquest = c
	ts.top = 108.0


var _spec_label: Control


## 점령전: 다시 나왔다 → 구경 화면에서 치웠던 것을 되돌린다
func end_spectating() -> void:
	_crosshair.visible = true
	_dir_ind.visible = true
	for s in _slots:
		s.modulate.a = 1.0
	_ult.visible = true
	_gauge_label.visible = true
	if is_instance_valid(_spec_label):
		_spec_label.queue_free()


## 2대2: 내가 쓰러져 우리 편을 보는 중. 내 조준점과 스킬 칸은 치우고 누구를 보는지 알려 준다
func set_spectating_name(text: String) -> void:
	if is_instance_valid(_spec_label):
		_spec_label.text = text


func set_spectating(text: String) -> void:
	_crosshair.visible = false
	_dir_ind.visible = false
	for s in _slots:
		s.modulate.a = 0.25
	_ult.visible = false
	_gauge_label.visible = false
	var l := _chip_label("", 18)
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.position = Vector2(0, -150)
	_fight.add_child(l)
	_spec_label = l
	l.text = text   # 자리를 잡은 뒤에 넣어야 가운데서 양쪽으로 늘어난다


## 조준점 둘레 방향 표시가 따라갈 상대 (여럿이면 가장 먼저 닿을 공격을 하는 상대)
func set_dir_source(d: Duelist) -> void:
	_dir_ind.opponent = d


## 내 캐릭터: 스킬 칸을 채운다
func set_player(p: Player) -> void:
	_player = p
	_dir_ind.player = p
	_wheel.kit = p.emotes
	_my_name.text = PlayerProfile.display()   # 내 닉네임 (캐릭터 이름은 처음 화면·일시정지 메뉴에)
	_board.me = _my_name.text
	_hp_bar.set_value_now(p.hp, p.max_hp)
	_stamina_bar.set_value_now(p.stamina, p.max_stamina)
	set_player_hp(p.hp, p.max_hp)
	set_gauge(p.gauge, Weapons.GAUGE_MAX)
	p.gauge_changed.connect(set_gauge)
	_ammo_name = Weapons.ammo_name(p.weapon)
	p.ammo_changed.connect(set_ammo)
	set_ammo(p.ammo, p.ammo_max)
	set_player_slots()


## 스킬 칸 (이름과 키)
func set_player_slots() -> void:
	var p := _player
	for i in _slots.size():
		var slot: HudParts.SkillSlot = _slots[i]
		if i >= p.build.skills.size():
			slot.visible = false
			continue
		var s: String = p.build.skills[i]
		var d: Dictionary = CharacterBuild.SKILLS[s]
		slot.skill = s
		slot.visible = true
		slot.title = d.name
		slot.active = d.active
		var k := p.build.key_slot(s)
		slot.key = GameSettings.key_label("skill%d" % (k + 1)) if k >= 0 else "자동"
		slot.queue_redraw()


func _make_slot(i: int) -> HudParts.SkillSlot:
	var slot := HudParts.SkillSlot.new()
	slot.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	slot.size = Vector2(104, 92)
	slot.position = Vector2(-252 + i * 112, -118)
	slot.visible = false
	_fight.add_child(slot)
	return slot


func _update_slots() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var kit := _player.skills
	for slot: HudParts.SkillSlot in _slots:
		if slot.skill == "" or not slot.visible:
			continue
		var s: String = slot.skill
		var d: Dictionary = CharacterBuild.SKILLS[s]
		var ratio := 0.0
		var text := ""
		var ok := true
		var left := 0.0
		if d.active:
			left = kit.cooldown_left(s)
			ratio = kit.cooldown_ratio(s)
			if kit.cooldown_left(s) > 0.0:
				text = "%.0f초" % ceilf(kit.cooldown_left(s))
				ok = false
			elif _player.stamina < float(d.stamina):
				text = "기력 부족"
				ok = false
		elif s == "double_jump" and not kit.double_jump_left():
			ok = false
		if s == "sprint" and kit.sprint_on:
			ratio = 0.0
			text = "켜짐"
			ok = true
		if s == "steal" and ok:
			# 지금 훔치면 무엇을 쓰게 되나
			var got := _player.steal_preview()
			ok = got != ""
			text = "→ " + str(CharacterBuild.SKILLS[got].name) if ok else "아직 없음"
		var is_on: bool = s == "sprint" and kit.sprint_on
		if is_on:
			left = 0.0
		elif left > 0.0:
			text = ""   # 남은 초는 칸 가운데 큰 숫자로
		slot.set_state(ratio, left, ok, text, is_on)
	# 지금 걸린 스킬 효과 (내 것, 상대가 건 것)
	var lines: Array = []
	if kit.haste_active():
		lines.append("질풍  %.1f초" % kit.haste_left())
	if kit.sprint_on:
		lines.append("질주 모드  (맞으면 1.5배!)")
	if kit.cloaked():
		lines.append("투명  %.1f초" % kit.cloak_t)
	if kit.barrier_up():
		lines.append("반사 방벽")
	if kit.slowed():
		lines.append(("시간 감속에 걸림  %.1f초" if kit.slow_kind == "time" else "느려짐  %.1f초") % kit.slow_t)
	if kit.is_marked():
		lines.append("표식 당함! 다음 한 방이 아프다")
	var foe_kit: SkillKit = null
	if _player.opponent != null and is_instance_valid(_player.opponent) and _player.opponent.get("skills") is SkillKit:
		foe_kit = _player.opponent.skills
		if foe_kit.slowed() and foe_kit.slow_kind == "time":
			lines.append("상대 시간 감속  %.1f초" % foe_kit.slow_t)
		if foe_kit.is_marked():
			lines.append("상대에게 표식  %.0f초" % ceilf(foe_kit.marked_t))
	_haste_label.text = "\n".join(lines)
	# 아래 끝은 그대로 두고 줄이 늘면 위로 자란다 (앵커 기준 거리)
	_haste_label.offset_bottom = -166.0
	_haste_label.offset_top = -190.0 - 22.0 * maxi(lines.size() - 1, 0)
	# 내게 걸린 시간 감속·표식·질주·투명은 화면 효과(SkillFx.make_screen)도 같이 그리므로 테두리는 옅게
	var c := Color(1, 1, 1, 0)
	if kit.slowed() and kit.slow_kind == "time":
		c = Color(SkillFx.C_SLOW, 0.5)
	elif foe_kit != null and foe_kit.slowed() and foe_kit.slow_kind == "time":
		c = Color(SkillFx.C_SLOW, 0.45)
	elif kit.is_marked():
		c = Color(1.0, 0.25, 0.55, 0.3 + 0.12 * sin(Time.get_ticks_msec() * 0.008))
	elif kit.sprint_on:
		c = Color(SkillFx.C_SPRINT, 0.25)
	elif kit.cloaked():
		c = Color(SkillFx.C_DECOY, 0.35)
	elif kit.slowed():
		c = Color(0.6, 0.65, 0.8, 0.5)
	_skill_vignette.modulate = _skill_vignette.modulate.lerp(c, clampf(get_process_delta_time() * 8.0, 0.0, 1.0))


func on_player_damaged(amount: int) -> void:
	if amount <= 0:
		return
	var big := 0.25
	if _player and is_instance_valid(_player):
		big = float(amount) / maxf(float(_player.max_hp), 1.0)
		(_damage_dir as HudParts.DamageDir).add(_player.last_hit_dir, 0.4 + big * 5.0)
	_damage_flash = clampf(0.55 + big * 4.0, 0.55, 1.0)


func set_stats(hits: int, knockdowns: int) -> void:
	_stats.text = "맞힌 횟수  %d\n쓰러뜨린 허수아비  %d" % [hits, knockdowns]


## 연습장 피해 측정, 에임 연습 남은 시간 (오른쪽 위)
func set_stats_text(text: String) -> void:
	_stats.text = text


## 에임 연습 결과 [맞힌 수, 최고 기록, 새 기록인가] (Game 이 정하고 "aim_done" 메뉴가 쓴다)
var aim_result: Array = []


## 보스전 결과 {"best": 초, "new": 새 기록인가, "phase": 쓰러진 단계}
var boss_result := {}


## 보스전 화면 표시 (scripts/ui/boss_bar.gd)
func add_boss_bar(bar: Control) -> void:
	_fight.add_child(bar)
	_fight.move_child(bar, 0)


func set_counter_window(open: bool) -> void:
	_counter = 1.0 if open else 0.0


func pulse_crosshair() -> void:
	_pulse = 1.0


func show_event(text: String, color: Color) -> void:
	_event_label.text = text
	_event_label.modulate = color
	_event_label.scale = Vector2.ONE
	if _event_tween and _event_tween.is_valid():
		_event_tween.kill()
	var tw := create_tween()
	_event_tween = tw
	tw.tween_interval(0.5)
	tw.tween_property(_event_label, "modulate:a", 0.0, 0.35)


## 큰 글자 밑에 작은 줄 하나 (라운드 점수 "1 : 0")
func show_big_sub(text: String, color: Color, hold := 1.0) -> void:
	_big_sub.text = text
	_big_sub.modulate = color
	if _sub_tween and _sub_tween.is_valid():
		_sub_tween.kill()
	var tw := create_tween()
	_sub_tween = tw
	tw.set_speed_scale(1.0 / maxf(Engine.time_scale, 0.05))
	tw.tween_interval(hold)
	tw.tween_property(_big_sub, "modulate:a", 0.0, 0.25)


## 라운드 시작: 나 VS 상대 (sub: "2 라운드  1 : 0" 같은 밑줄)
func versus(sub := "") -> void:
	var me := _my_name.text if _my_name.text != "" else "나"
	_match_fx.versus("우리 팀" if _squad_strip is TeamStrip else me, _enemy_title, sub)


func count(text: String) -> void:
	_match_fx.count(text)


func fight() -> void:
	_match_fx.fight()


## 마지막 한 방 (번쩍 + 충격 고리 + 속도선). calm() 으로 속도선을 거둔다
func finisher(won: bool) -> void:
	_match_fx.finisher(won)


func calm() -> void:
	_match_fx.calm()


func show_big(text: String, color: Color, hold := 0.35) -> void:
	_big_label.text = text
	_big_label.modulate = color
	_big_label.scale = Vector2(1.4, 1.4)
	if _big_tween and _big_tween.is_valid():
		_big_tween.kill()   # 앞 글자가 사라지던 중이면 멈춘다 (새 글자가 흐려지지 않게)
	var tw := create_tween()
	_big_tween = tw
	tw.tween_property(_big_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(_big_label, "modulate:a", 0.0, 0.2)


func _process(delta: float) -> void:
	_update_slots()
	_update_zip_hint()
	_fps.visible = GameSettings.show_fps
	if _fps.visible:
		_fps.text = "FPS %d" % Engine.get_frames_per_second()
	_update_net_label()
	# 필살기가 준비되면 게이지가 깜빡인다
	_ult.charged = _gauge_ready
	_ult.queue_redraw()
	_gauge_label.modulate = Color(1.0, 0.85, 0.4) if _gauge_ready else Color(1, 1, 1, 0.75)
	_hp_bar.warn = 0.35 + 0.55 * _heartbeat() if _low_hp else 0.0
	# 심장 소리: 화면 깜빡임과 같은 박자 (한 박자마다 한 번). 메뉴가 열려 있으면 안 낸다
	var beat_i := int(Time.get_ticks_msec() / 950)
	if _low_hp and _fight.visible and beat_i != _beat_i:
		Audio.play("heartbeat")
	_beat_i = beat_i
	_hp_num.modulate = Color(1.0, 0.5, 0.45) if _low_hp else Color.WHITE
	_pulse = maxf(_pulse - delta * 5.0, 0.0)
	var ch := _crosshair as Crosshair
	ch.pulse = _pulse
	ch.queue_redraw()
	# 붉은 테두리: 맞은 순간 번쩍 + 체력이 낮으면 심장 박동처럼 깜빡임
	_damage_flash = maxf(_damage_flash - delta * 2.2, 0.0)
	var low := 0.0
	if _low_hp:
		low = 0.3 + 0.32 * _heartbeat()
	_vignette.modulate.a = maxf(_damage_flash, low)
	# 상대에게 넣은 피해 숫자: 잠깐 떠 있다가 사라진다
	if _enemy_dmg_t > 0.0:
		var real := delta / maxf(Engine.time_scale, 0.05)
		_enemy_dmg_t -= real
		_enemy_dmg.scale = _enemy_dmg.scale.move_toward(Vector2.ONE, real * 3.0)
		_enemy_dmg.modulate.a = clampf(_enemy_dmg_t / 0.35, 0.0, 1.0)
	var target_a := 0.0
	if _counter > 0.0:
		target_a = 0.75 + sin(Time.get_ticks_msec() / 1000.0 * 18.0) * 0.25
	_counter_vignette.modulate.a = move_toward(_counter_vignette.modulate.a, target_a, delta * 6.0)


var _beat_i := 0

## 체력이 낮을 때 심장 박동: 쿵-쿵 두 번 뛰고 쉰다 (0~1)
func _heartbeat() -> float:
	var t := fposmod(Time.get_ticks_msec() / 1000.0, 0.95)
	return maxf(exp(-pow((t - 0.08) / 0.06, 2.0)), 0.7 * exp(-pow((t - 0.3) / 0.07, 2.0)))


## 변칙 규칙: 왼쪽 위에 켜진 규칙을 늘어놓는다. 처음엔 설명까지, 싸움이 시작되고 조금 지나면 이름만
var _party_box: VBoxContainer


func set_party(rules: Array) -> void:
	if rules.is_empty():
		return
	_party_box = VBoxContainer.new()
	_party_box.position = Vector2(16, 52)
	_party_box.add_theme_constant_override("separation", 4)
	_party_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fight.add_child(_party_box)
	for r in rules:
		var l := _chip_label("%s  ·  %s" % PartyRules.INFO[r], 15)
		l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		l.add_theme_color_override("font_color", UiStyle.GOLD)
		l.set_meta("short", PartyRules.title(r))
		_party_box.add_child(l)
	_update_help()


func fold_party() -> void:
	if _party_box == null:
		return
	await get_tree().create_timer(6.0, false).timeout
	for l in _party_box.get_children():
		(l as Label).text = l.get_meta("short")


## 온라인 대결 중: 핑과 연결 상태. 느리거나 끊길 듯하면 색으로 알려 준다
func _update_net_label() -> void:
	var net := Net.link()
	if not Net.online and net.in_quick() and _fight.visible:
		# AI와 연습하며 사람 상대를 찾는 중
		_net_label.visible = true
		_net_label.text = "사람 상대 찾는 중 %s  ·  찾으면 바로 이동해요" % _clock(net.search_time())
		_net_label.modulate = Color(0.7, 0.9, 1.0, 0.85)
		return
	_net_label.visible = Net.online and _fight.visible
	if not _net_label.visible:
		return
	var t := "핑 %dms" % int(net.ping_ms)
	var c := Color(1, 1, 1, 0.6)
	match net.quality():
		"slow":
			t = "인터넷이 느려요 · " + t
			c = Color(1.0, 0.75, 0.35)
		"unstable":
			t = "연결이 불안정해요…"
			c = Color(1.0, 0.45, 0.4)
	if net.sim:
		t += "  (느린 인터넷 흉내 %s)" % net.sim.describe()
	_net_label.text = t
	_net_label.modulate = c


# ---------------- 경기장 소식, 높이 조작법 ----------------

var _arena_status: Label
var _help2: Label


## 위 가운데 (상대 체력 아래): "다음 붕괴 12초"
func set_arena_status(text: String) -> void:
	if _arena_status == null:
		_arena_status = _chip_label("", 15)
		_arena_status.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_arena_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_arena_status.position = Vector2(0, 130)
		_arena_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fight.add_child(_arena_status)
	_arena_status.visible = _mode == "duel" and text != ""
	_arena_status.text = text
	var urgent := text.begins_with("붕괴")
	_arena_status.modulate = Color(1.0, 0.45, 0.3) if urgent else Color(1, 1, 1, 0.85)


## 조작법 아래에 높이 관련 조작을 덧붙인다
func _update_zip_hint() -> void:
	var on := is_instance_valid(_player) and _fight.visible and not _player.zip_end_here().is_empty()
	if on and not _zip_hint.visible:
		_zip_hint.text = "%s  짚라인 타기" % GameSettings.key_label("grab")
	_zip_hint.visible = on


func add_vertical_help() -> void:
	if _help2 != null:
		return
	_help2 = Label.new()
	_help2.text = GameSettings.fill(HELP2_TEXT)
	_help2.add_theme_font_size_override("font_size", 14)
	_help2.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7, 0.92))
	_help2.add_theme_constant_override("outline_size", 5)
	_help_col.add_child(_help2)


# ---------------- 불러오는 화면 ----------------
## 경기 시작·다음 라운드·메뉴로 돌아갈 때: 버튼을 누르자마자 이 화면을 띄우고, 그 뒤에서 경기장을 만든다.
## 새 장면도 이 화면을 켠 채 시작해서, 화면이 안정될 때(처음 그릴 때 멈칫하는 것이 끝날 때)까지 뒤에서 준비한 뒤 부드럽게 걷는다.
## 그래서 준비하는 동안 멈춘 경기 화면이 뚝뚝 끊겨 보이지 않는다.

## 다시 불러오기 직전에 켰나 (장면이 바뀌어도 남는다 → 새 HUD 도 켠 채 시작)
static var loading_carry := false

var _loading: Control
var _loading_title: Label
var _loading_bar: ColorRect
var _loading_track: Control
var _loading_tween: Tween
var _warm_texts := false


func show_loading(title := "") -> void:
	loading_carry = true
	if _loading == null:
		_loading = Control.new()
		_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
		_loading.mouse_filter = Control.MOUSE_FILTER_STOP
		var bg := ColorRect.new()
		bg.color = UiStyle.NAVY_DEEP
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_loading.add_child(bg)
		var deco := Backdrop.new()
		deco.set_anchors_preset(Control.PRESET_FULL_RECT)
		_loading.add_child(deco)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		_loading.add_child(center)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 14)
		center.add_child(col)
		_loading_title = Label.new()
		_loading_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_loading_title.add_theme_font_override("font", UiStyle.display())
		_loading_title.add_theme_font_size_override("font_size", 46)
		_loading_title.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
		col.add_child(_loading_title)
		# 금색 줄: 가운데에서 좌우로 천천히 오가는 짧은 빛
		var track := Control.new()
		_loading_track = track
		track.custom_minimum_size = Vector2(260, 4)
		col.add_child(track)
		var rail := ColorRect.new()
		rail.color = Color(1, 1, 1, 0.12)
		rail.set_anchors_preset(Control.PRESET_FULL_RECT)
		track.add_child(rail)
		_loading_bar = ColorRect.new()
		_loading_bar.color = UiStyle.GOLD
		_loading_bar.size = Vector2(70, 4)
		track.add_child(_loading_bar)
		var hint := Label.new()
		hint.text = "불러오는 중"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size", 18)
		hint.add_theme_color_override("font_color", Color(0.86, 0.9, 1.0, 0.8))
		col.add_child(hint)
		_root.add_child(_loading)
	_loading_title.text = title if title != "" else " "
	_root.move_child(_loading, -1)
	_loading.visible = true
	_loading.modulate.a = 1.0
	if _loading_tween and _loading_tween.is_valid():
		_loading_tween.kill()
	_loading_tween = create_tween().set_loops()
	_loading_tween.tween_property(_loading_bar, "position:x", 190.0, 0.7).from(0.0).set_trans(Tween.TRANS_SINE)
	_loading_tween.tween_property(_loading_bar, "position:x", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	# 웹: 맵을 만들고 그림 재료를 준비하는 동안엔 게임이 화면을 못 그려 금색 줄이 멈춘다.
	# 그래서 같은 자리에 같은 줄을 웹 페이지 쪽(export_presets 의 head_include)에 그려, 게임이 바빠도 브라우저가 계속 움직이게 한다.
	if _web_loading(true):
		_loading_track.modulate.a = 0.0


## 웹 페이지 쪽 불러오는 줄 켜고 끄기. 웹이 아니거나 페이지에 그 줄이 없으면 false
static func _web_loading(on: bool) -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("!!(window.bdLoad && window.bdLoad(%s))" % ("true" if on else "false")))


func is_loading() -> bool:
	return _loading != null and _loading.visible


## 불러오는 화면을 부드럽게 걷는다
func hide_loading(fade := 0.35) -> void:
	loading_carry = false
	end_warm_texts()
	if not is_loading():
		_web_loading(false)
		return
	_web_loading(false)   # 웹 페이지 쪽 줄도 같이 사라진다 (페이지가 스스로 0.35초 동안 흐려짐)
	var tw := create_tween()
	tw.tween_property(_loading, "modulate:a", 0.0, fade).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		_loading.visible = false
		if _loading_tween and _loading_tween.is_valid():
			_loading_tween.kill())


## 처음 쓰는 큰 글자는 그 순간 글자 모양을 만드느라 멈칫한다 ("3·2·1·싸워라!").
## 불러오는 화면 뒤에서 미리 한 번 그려 둔다.
func begin_warm_texts() -> void:
	_warm_texts = true
	_big_label.text = "321 싸워라! 결승 라운드"
	_big_label.modulate = Color(1, 1, 1, 1)
	_big_sub.text = "0123456789 : "
	_big_sub.modulate = Color(1, 1, 1, 1)
	_match_fx.warm([_my_name.text, _enemy_title])


func end_warm_texts() -> void:
	if not _warm_texts:
		return
	_warm_texts = false
	_match_fx.warm([])
	_big_label.modulate.a = 0.0
	_big_sub.modulate.a = 0.0
