extends Node
## 게임 이름을 "Champion" 에서 "Bound Duelist" 로 바꾸면서 컴퓨터(Windows 등)의 저장 폴더 이름도 바뀌었다.
##   예전: .../app_userdata/Champion       지금: .../app_userdata/Bound Duelist
## 예전 폴더에 저장(캐릭터, 설정, 전적, 실력 점수)이 있고 새 폴더가 비어 있으면, 처음 켤 때 한 번 그대로 옮겨 온다.
## 다른 자동 로드(AudioDirector 등)가 설정을 읽기 전에 돌도록 project.godot 의 autoload 맨 앞에 둔다.
## 웹 버전은 브라우저 저장소(/userfs)를 쓰므로 이름과 상관없어 아무 일도 하지 않는다.

const OLD_NAME := "Champion"


func _init() -> void:
	if OS.has_feature("web"):
		return
	var new_dir := OS.get_user_data_dir()
	if new_dir.get_file() == OLD_NAME:
		return
	var old_dir := new_dir.get_base_dir().path_join(OLD_NAME)
	if not DirAccess.dir_exists_absolute(old_dir):
		return
	if _has_files(new_dir):
		return  # 새 폴더에 이미 저장이 있으면 건드리지 않는다
	_copy_files(old_dir, new_dir)


static func _has_files(dir_path: String) -> bool:
	var d := DirAccess.open(dir_path)
	if d == null:
		return false
	for f in d.get_files():
		if f.ends_with(".cfg"):
			return true
	return false


static func _copy_files(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	var d := DirAccess.open(from)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	# 하위 폴더(셰이더 캐시 등)는 엔진이 다시 만들므로 옮기지 않는다. 저장은 모두 맨 위 .cfg 파일이다.
