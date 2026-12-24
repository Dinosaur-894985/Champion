class_name MapBackdrop
extends Control
## 메뉴 뒤 배경: 고른 맵의 사진(assets/ui/maps/<맵>.webp, tests/map_bg_shots.gd 로 찍음).
## 맵을 바꾸면 부드럽게 겹쳐 넘어가고, 고른 동안 아주 천천히 다가간다. "랜덤"이면 맵들을 돌아가며 보여 준다.
## 맵을 진짜로 새로 만들면 몇 초씩 멈추므로 사진을 쓴다.

const FADE := 0.35          # 넘어가는 시간 (초)
const RANDOM_STAY := 3.0    # 랜덤: 한 맵을 보여 주는 시간
const ZOOM := 0.06          # 다가가는 정도
const ZOOM_TIME := 14.0

var choice := ""            # 고른 것 ("" = 끔, "random" 포함)
var shown := ""             # 지금 보이는 맵
var _tex: Texture2D
var _old: Texture2D
var _t := 0.0               # 지금 사진이 나온 뒤 지난 시간
var _old_t := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	show_behind_parent = true
	visible = false


## c: 맵 하나, "random", "" (끄고 뒤 경기장을 그대로 비춘다). 같은 것을 다시 부르면 아무 일도 없다
func show_choice(c: String) -> void:
	if c == choice:
		return
	var was_on := visible
	choice = c
	visible = c != ""
	if c == "":
		shown = ""
		_tex = null
		_old = null
		return
	if c == "random":
		_go(_next_map(), was_on)
	elif c != shown:
		_go(c, was_on)


static func path(m: String) -> String:
	return "res://assets/ui/maps/%s.webp" % m


func _next_map() -> String:
	return Arena.MAP_ORDER[(Arena.MAP_ORDER.find(shown) + 1) % Arena.MAP_ORDER.size()]


func _go(m: String, fade: bool) -> void:
	_old = _tex if fade else null
	_old_t = _t
	_tex = load(path(m))
	shown = m
	_t = 0.0 if _old else FADE
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var d := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)   # 느린 시간 중에도 같은 빠르기
	_t += d
	_old_t += d
	if choice == "random" and _t >= RANDOM_STAY:
		_go(_next_map(), true)
	if _old and _t >= FADE:
		_old = null
	queue_redraw()


func _draw() -> void:
	if _old:
		_photo(_old, _old_t, 1.0)
	if _tex:
		_photo(_tex, _t, smoothstep(0.0, FADE, _t))


## 화면 비율이 달라도 빈 곳 없이 꽉 차게
func _photo(tex: Texture2D, t: float, alpha: float) -> void:
	var ts := tex.get_size()
	var k := maxf(size.x / ts.x, size.y / ts.y) * (1.0 + ZOOM * (1.0 - exp(-t / ZOOM_TIME)))
	draw_texture_rect(tex, Rect2((size - ts * k) / 2.0, ts * k), false, Color(1, 1, 1, alpha))
