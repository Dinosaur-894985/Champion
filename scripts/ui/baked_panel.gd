class_name BakedPanel
extends Control
## 잘 안 바뀌는 글자 판을 한 번만 그려 그림 한 장으로 붙여 두는 상자.
## Godot 4.3 은 화면 글자를 한 글자마다 따로 그린다 (조작법처럼 긴 글은 그리는 횟수가 천 번이 넘는다).
## 여기에 넣은 내용은 글이 바뀌거나 창 크기가 바뀔 때만 다시 그리고, 나머지 때는 그림 한 장만 그린다.
## 창 크기에 맞춰 실제 화면 픽셀 크기로 그리므로 글자가 흐려지지 않는다.
##   var bp := BakedPanel.new(); parent.add_child(bp); bp.content.add_child(라벨) ... 글을 바꾼 뒤 bp.refresh()

## 여기에 글자·판을 넣는다 (SubViewport 안의 Control)
var content: Control

var _vp: SubViewport
var _view: TextureRect
var _scale := -1.0


func _init(theme_from: Theme = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	var holder := Control.new()   # 내용이 자기 크기대로 서게 (SubViewport 바로 아래는 크기가 화면에 맞춰진다)
	holder.theme = theme_from
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(holder)
	content = VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(content)
	content.minimum_size_changed.connect(refresh)
	_view = TextureRect.new()
	_view.texture = _vp.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)


func _ready() -> void:
	get_viewport().size_changed.connect(refresh)
	visibility_changed.connect(refresh)
	refresh.call_deferred()


## 글을 바꿨거나 크기가 바뀌었으면 다시 그린다
func refresh() -> void:
	if not is_inside_tree() or not content:
		return
	var size_ui := content.get_combined_minimum_size()
	content.size = size_ui
	custom_minimum_size = size_ui
	# 이 판이 실제 화면에서 몇 배로 커지나 (창이 기본 1600×900 보다 크면 1보다 크다)
	var s := maxf(get_viewport().get_final_transform().get_scale().x, 0.25)
	_scale = s
	_vp.size = Vector2i(ceili(size_ui.x * s), ceili(size_ui.y * s))
	_vp.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(s, s))
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
