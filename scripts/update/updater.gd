class_name GameUpdater
extends Node
## 게임 안 업데이트 (Windows 앱만). project.godot 에 "Updater" 로 맨 앞에 자동 등록된다.
##
## 1) 처음 화면이 열리면 Releases(latest)의 version.json 을 읽어 내 버전보다 새것인지 본다.
## 2) 플레이어가 버튼을 누르면 zip 을 받아 해시를 확인하고, 게임 폴더 안 BoundDuelist_update/new 에 푼다.
## 3) 켜져 있는 exe 는 덮어쓸 수 없으므로, 방금 푼 새 게임을 화면 없이(--headless) "apply_update" 로 켜고 나는 꺼진다.
## 4) 새 게임은 옛 게임이 꺼지기를 기다렸다가 파일을 바꾸고(실패하면 되돌림) 바뀐 게임을 켠다.
## 5) 다시 켜진 게임이 받은 파일(BoundDuelist_update 폴더)을 지운다.
## 명령 창(bat, PowerShell)을 쓰지 않아서 한글 폴더에서도 되고 백신이 의심할 일도 적다.
##
## 버전 번호는 CI(.github/workflows/build.yml)가 application/config/version 에 적는다.
## 번호가 없으면(에디터, 점검) 이 기능은 꺼져 있다. 웹 버전은 늘 최신이라 필요 없다.

signal changed

## 자동 등록된 하나. 점검 스크립트(-s)에서는 자동 등록 이름을 바로 쓸 수 없어서 GameUpdater.node 로 부른다
static var node: GameUpdater

enum State { IDLE, CHECKING, AVAILABLE, DOWNLOADING, UNPACKING, RESTARTING, FAILED, DONE }

const RELEASE_URL := "https://github.com/dinosaur-894985/champion/releases/download/latest/"
const RELEASE_PAGE := "https://github.com/dinosaur-894985/champion/releases/tag/latest"
const ZIP_NAME := "BoundDuelist-Windows.zip"
const EXE_NAME := "BoundDuelist.exe"
const WORK_DIR := "BoundDuelist_update"
## 이 시간(초) 동안 한 조각도 못 받으면 끊긴 것으로 본다
const STALL := 30.0
## 처음 화면에 있는 동안 다시 확인하는 간격(초). 켜 둔 채 새 버전이 나와도 알 수 있게
const RECHECK := 600.0
## 확인하지 못했을 때(켜자마자 인터넷이 아직 안 붙었거나 등) 다시 해 보는 간격(초)
const RETRY := 20.0
## 옛 게임이 꺼지기를 기다리는 시간(초)
const WAIT_EXIT := 60.0

var state := State.IDLE
var remote := {}          # version.json 내용 {build, size, sha256, notes}
var error := ""
## 마지막 확인을 못 했으면 그 까닭 (처음 화면 왼쪽 아래에 보여 준다), 했으면 ""
var check_error := ""
## 점검용으로 바꿀 수 있는 것들
var base_url := RELEASE_URL
var local_build := 0
var game_dir := ""

var _http: HTTPRequest
var _checked_at := -INF
var _dismissed := 0           # '나중에' 를 누른 버전. 더 새 버전이 나올 때까지 알림 칸을 띄우지 않는다
var _download_after_check := false
var _got := 0
var _got_at := 0.0
var _thread: Thread
var _home_since := INF


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if node == null:
		node = self
	if OS.has_feature("web"):
		return
	game_dir = OS.get_executable_path().get_base_dir()
	local_build = int(str(ProjectSettings.get_setting("application/config/version", "")))
	var args := OS.get_cmdline_user_args()
	if "apply_update" in args:
		_apply_and_exit(args)
		return
	for a in args:
		# 점검용(.github/workflows/update-windows.yml): 이 주소를 보고, 버튼을 누른 것처럼 바로 업데이트한다
		if a.begins_with("update_test="):
			base_url = a.trim_prefix("update_test=")
			local_build = 1
			_download_after_check = true
	if "updated" in args:
		state = State.DONE
	elif "update_failed" in args:
		state = State.FAILED
		error = "파일을 바꾸지 못해서 원래 버전으로 켰어요"


func _ready() -> void:
	set_process(false)
	if supported():
		_clean_up()
		var timer := Timer.new()
		timer.wait_time = 5.0
		timer.timeout.connect(func(): if _at_home(): check())
		add_child(timer)
		timer.start()


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func supported() -> bool:
	return local_build > 0 and OS.has_feature("windows")


func version_text() -> String:
	return "버전 %d" % local_build if local_build > 0 else ""


## 처음 화면이 열릴 때와 열려 있는 동안 부른다. 때가 됐으면 새 버전이 있는지 확인한다
func check() -> void:
	if not supported() or state != State.IDLE or _now() - _checked_at < (RECHECK if check_error == "" else RETRY):
		return
	_request_version()


## 처음 화면 왼쪽 아래 버튼: 기다리지 않고 바로 확인. 이미 새 버전을 아는데 '나중에' 를 눌렀던 것이면 알림을 다시 띄운다
func check_now() -> void:
	if not supported() or state != State.IDLE:
		return
	_dismissed = 0
	_request_version()


## 새 버전이 있는 걸 안다
func has_newer() -> bool:
	return int(remote.get("build", 0)) > local_build


## '지금 업데이트' / '다시 하기'
func start() -> void:
	if state == State.AVAILABLE:
		_download()
	elif state == State.FAILED:
		# 그사이 더 새 버전이 올라왔을 수 있으니 처음부터 다시
		_download_after_check = true
		_request_version()


## '나중에' / '확인': 이번에 켜 둔 동안은 같은 버전으로 다시 묻지 않는다
func dismiss() -> void:
	if state in [State.AVAILABLE, State.FAILED, State.DONE]:
		if state != State.DONE:
			_dismissed = int(remote.get("build", 0))
		_set_state(State.IDLE)
		check()


## 받는 중 0~1
func progress() -> float:
	return clampf(float(_got) / maxf(float(remote.get("size", 0)), 1.0), 0.0, 1.0)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _set_state(s: State) -> void:
	state = s
	changed.emit()


func _fail(why: String) -> void:
	push_warning("업데이트 실패: " + why)
	error = why
	_download_after_check = false
	set_process(false)
	_remove_tree(_work_dir())
	_set_state(State.FAILED)


func _work_dir() -> String:
	return game_dir.path_join(WORK_DIR)


func _new_http(done: Callable) -> void:
	if _http:
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.use_threads = true
	add_child(_http)
	_http.request_completed.connect(done)


# ---------------- 확인 ----------------

func _request_version() -> void:
	_checked_at = _now()
	_set_state(State.CHECKING)
	_new_http(_on_version)
	_http.timeout = 20.0
	if _http.request(base_url + "version.json") != OK:
		_on_version(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _on_version(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var wanted := _download_after_check
	_download_after_check = false
	var info = null
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		info = JSON.parse_string(body.get_string_from_utf8())
	if not info is Dictionary or int(info.get("build", 0)) <= 0 or int(info.get("size", 0)) <= 0 \
			or str(info.get("sha256", "")).length() != 64:
		check_error = "인터넷 %d·%d" % [result, code]
		push_warning("업데이트 확인 실패: 결과 %d, 응답 %d" % [result, code])
		if wanted:
			_fail("새 버전 정보를 받지 못했어요. 인터넷 연결을 확인해 주세요")
		else:
			_set_state(State.IDLE)
		return
	remote = info
	check_error = ""
	if not has_newer() or (int(remote.build) == _dismissed and not wanted):
		_set_state(State.IDLE)
	elif wanted:
		_download()
	else:
		_set_state(State.AVAILABLE)


# ---------------- 받기 ----------------

func _download() -> void:
	_remove_tree(_work_dir())
	# 쓸 수 없는 폴더(Program Files 등)면 받기 전에 알려 준다
	if DirAccess.make_dir_recursive_absolute(_work_dir()) != OK:
		_fail("게임 폴더에 파일을 쓸 수 없어요. 게임을 다른 폴더로 옮기거나 직접 받아 주세요")
		return
	_got = 0
	_got_at = _now()
	_new_http(_on_zip)
	_http.download_file = _work_dir().path_join(ZIP_NAME)
	if _http.request(base_url + ZIP_NAME) != OK:
		_fail("내려받기를 시작하지 못했어요")
		return
	set_process(true)
	_set_state(State.DOWNLOADING)


func _process(_delta: float) -> void:
	if state == State.DOWNLOADING:
		var n := _http.get_downloaded_bytes()
		if n != _got:
			_got = n
			_got_at = _now()
		elif _now() - _got_at > STALL:
			_http.cancel_request()
			_fail("내려받기가 멈췄어요. 인터넷 연결을 확인해 주세요")
	elif state == State.UNPACKING and _thread.is_started():
		if not _thread.is_alive():
			var why: String = _thread.wait_to_finish()
			_home_since = INF
			if why != "":
				_fail(why)
	elif state == State.UNPACKING:
		# 받는 동안 대결을 시작했을 수 있다. 처음 화면이 2초 이어서 보일 때만 껐다 켠다 (경기 도중에 끄지 않게)
		if not _at_home():
			_home_since = INF
		elif _home_since == INF:
			_home_since = _now()
		elif _now() - _home_since > 2.0:
			set_process(false)
			_restart()


func _on_zip(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if state != State.DOWNLOADING:
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("내려받지 못했어요. 인터넷 연결이나 남은 저장 공간을 확인해 주세요")
		return
	_thread = Thread.new()
	_thread.start(unpack.bind(_work_dir().path_join(ZIP_NAME), _work_dir().path_join("new"), str(remote.sha256)))
	_set_state(State.UNPACKING)


## zip 이 온전한지 확인하고 푼다. 잘 되면 "", 아니면 까닭
static func unpack(zip_path: String, to: String, sha256: String) -> String:
	if FileAccess.get_sha256(zip_path) != sha256.to_lower():
		return "받은 파일이 온전하지 않아요. 잠시 뒤에 다시 해 주세요"
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		return "받은 파일을 열지 못했어요"
	for f in zip.get_files():
		if f.ends_with("/"):
			continue
		var path := f.simplify_path()
		if path.is_absolute_path() or path.begins_with("..") or path.contains(":"):
			zip.close()
			return "받은 파일이 이상해요"
		var out := to.path_join(path)
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var file := FileAccess.open(out, FileAccess.WRITE)
		if file == null or not file.store_buffer(zip.read_file(f)):
			zip.close()
			return "압축을 풀지 못했어요. 남은 저장 공간을 확인해 주세요"
		file.close()
	zip.close()
	DirAccess.remove_absolute(zip_path)
	return "" if FileAccess.file_exists(to.path_join(EXE_NAME)) else "받은 파일에 게임이 없어요"


func _at_home() -> bool:
	return get_tree().get_nodes_in_group("start_screen").any(func(n): return n.is_visible_in_tree())


## 새 게임에게 파일 바꾸기를 맡기고 꺼진다
func _restart() -> void:
	var args := ["--headless", "--", "apply_update", "exe=" + OS.get_executable_path().get_file()]
	if DisplayServer.get_name() == "headless":
		args.append("headless")   # 점검 중이면 다시 켜지는 게임도 화면 없이
	var pid := OS.create_process(_work_dir().path_join("new").path_join(EXE_NAME), args)
	if pid <= 0:
		_fail("새 버전을 켜지 못했어요")
		return
	_set_state(State.RESTARTING)
	get_tree().quit()


# ---------------- 파일 바꾸기 (새로 받은 게임이 화면 없이 하는 일) ----------------

func _apply_and_exit(args: PackedStringArray) -> void:
	# 내 자리는 항상 <게임 폴더>/BoundDuelist_update/new 다. 아니면 아무것도 건드리지 않는다
	var from := OS.get_executable_path().get_base_dir()
	if from.get_file() == "new" and from.get_base_dir().get_file() == WORK_DIR:
		var to := from.get_base_dir().get_base_dir()
		var exe := EXE_NAME
		for a in args:
			if a.begins_with("exe="):
				exe = a.trim_prefix("exe=").get_file()
		var ok := wait_free(to.path_join(exe), WAIT_EXIT) and swap_files(from, to, exe)
		var again := ["--", "updated" if ok else "update_failed"]
		if "headless" in args:
			again.push_front("--headless")
		OS.create_process(to.path_join(exe), again)
	# 게임 화면을 불러오기 전에 바로 끝낸다
	OS.kill(OS.get_process_id())


## 파일을 쓸 수 있을 때까지(= 켜져 있던 게임이 꺼질 때까지) 기다린다
static func wait_free(path: String, seconds: float) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while FileAccess.file_exists(path):
		if FileAccess.open(path, FileAccess.READ_WRITE) != null:
			return true
		if Time.get_ticks_msec() > until:
			return false
		OS.delay_msec(200)
	return true


## from 안의 파일을 모두 to 로 옮긴다. 먼저 옆에 다 복사해 두고 이름만 바꿔치기하며, 하나라도 안 되면 모두 되돌린다.
## exe: 플레이어가 게임 파일 이름을 바꿨어도 그 이름 그대로 둔다
static func swap_files(from: String, to: String, exe: String) -> bool:
	var files := _list_files(from)
	var targets := PackedStringArray()
	for f in files:
		targets.append(to.path_join(exe if f == EXE_NAME else f))
	var ok := not files.is_empty()
	for i in files.size():
		DirAccess.make_dir_recursive_absolute(targets[i].get_base_dir())
		if DirAccess.copy_absolute(from.path_join(files[i]), targets[i] + ".new") != OK:
			ok = false
			break
	var swapped := 0
	if ok:
		for t in targets:
			if not _swap_one(t):
				ok = false
				break
			swapped += 1
	if not ok:
		for i in swapped:
			DirAccess.remove_absolute(targets[i])
			if FileAccess.file_exists(targets[i] + ".old"):
				DirAccess.rename_absolute(targets[i] + ".old", targets[i])
	for t in targets:
		for ext in [".new", ".old"]:
			if FileAccess.file_exists(t + ext):
				DirAccess.remove_absolute(t + ext)
	return ok


static func _swap_one(t: String) -> bool:
	# 백신이 새 파일을 잠깐 붙잡고 있을 수 있어 몇 번 다시 해 본다
	for i in 20:
		var had := FileAccess.file_exists(t)
		if not had or DirAccess.rename_absolute(t, t + ".old") == OK:
			if DirAccess.rename_absolute(t + ".new", t) == OK:
				return true
			if had:
				DirAccess.rename_absolute(t + ".old", t)
		OS.delay_msec(250)
	return false


static func _list_files(dir: String, prefix := "") -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		out.append(prefix + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_list_files(dir.path_join(d), prefix + d + "/"))
	return out


# ---------------- 치우기 ----------------

## 받은 파일 지우기. 파일을 바꿔 준 게임이 아직 꺼지는 중일 수 있어 몇 번 다시 해 본다
func _clean_up() -> void:
	for i in 10:
		if state not in [State.IDLE, State.CHECKING, State.AVAILABLE, State.DONE, State.FAILED] or _remove_tree(_work_dir()):
			return
		await get_tree().create_timer(1.5, true, false, true).timeout


static func _remove_tree(dir: String) -> bool:
	if not DirAccess.dir_exists_absolute(dir):
		return true
	for f in _list_files(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_remove_tree(dir.path_join(d))
	return DirAccess.remove_absolute(dir) == OK
