extends SceneTree
## 게임 안 업데이트 점검 (scripts/update/updater.gd): 작은 웹 서버를 띄우고 한글·빈칸 폴더에서
## 새 버전 확인 → 받기 → 풀기, 깨진 파일 거르기, 파일 바꾸기와 되돌리기, 치우기.
## 실행: godot --headless -s res://tests/update_test.gd

const PORT := 9147
const UPDATER := preload("res://scripts/update/updater.gd")

var _fail := []
var _server := TCPServer.new()
var _peers: Array[StreamPeerTCP] = []
var _served := {}
var _dir := ""


func _initialize() -> void:
	_dir = OS.get_user_data_dir().path_join("업데이트 점검")
	UPDATER._remove_tree(_dir)
	DirAccess.make_dir_recursive_absolute(_dir)
	_server.listen(PORT, "127.0.0.1")
	_run()


func _check(name: String, ok: bool, info := "") -> void:
	print("UPDATE %-34s %s  => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _process(_d: float) -> bool:
	while _server.is_connection_available():
		_peers.append(_server.take_connection())
	for p in _peers.duplicate():
		p.poll()
		if p.get_available_bytes() <= 0:
			continue
		var path: String = p.get_utf8_string(p.get_available_bytes()).get_slice(" ", 1).trim_prefix("/")
		var body: PackedByteArray = _served.get(path, PackedByteArray())
		p.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" \
				% ["200 OK" if path in _served else "404 Not Found", body.size()]).to_utf8_buffer() + body)
		_peers.erase(p)
	return false


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func _updater() -> Node:
	var u: Node = UPDATER.new()
	u.base_url = "http://127.0.0.1:%d/" % PORT
	u.local_build = 10
	u.game_dir = _dir
	root.add_child(u)
	return u


func _wait(u: Node, states: Array) -> void:
	for i in 600:
		if u.state in states:
			return
		await create_timer(0.02).timeout


func _run() -> void:
	await process_frame
	var S := UPDATER.State
	# 받을 zip
	var zip_path := _dir.path_join("src.zip")
	var z := ZIPPacker.new()
	z.open(zip_path)
	for f in [["BoundDuelist.exe", "새 게임"], ["CREDITS.txt", "새 글"], ["lib/new.dll", "새 부품"]]:
		z.start_file(f[0])
		z.write_file(str(f[1]).to_utf8_buffer())
		z.close_file()
	z.close()
	var zip := FileAccess.get_file_as_bytes(zip_path)
	var info := {"build": 10, "size": zip.size(), "sha256": FileAccess.get_sha256(zip_path), "notes": "점검"}
	_served = {"version.json": JSON.stringify(info).to_utf8_buffer(), UPDATER.ZIP_NAME: zip}

	var u := _updater()
	u._request_version()
	await _wait(u, [S.IDLE, S.AVAILABLE])
	_check("같은 버전이면 조용히", u.state == S.IDLE)
	info.build = 11
	_served["version.json"] = JSON.stringify(info).to_utf8_buffer()
	u._request_version()
	await _wait(u, [S.IDLE, S.AVAILABLE])
	_check("새 버전 알림", u.state == S.AVAILABLE)
	u.dismiss()
	u._request_version()
	await _wait(u, [S.IDLE, S.AVAILABLE])
	_check("나중에: 같은 버전은 다시 안 띄움", u.state == S.IDLE and u.has_newer())
	_served.erase("version.json")
	u._request_version()
	await _wait(u, [S.IDLE, S.AVAILABLE])
	_check("확인 못 하면 까닭을 남김", u.state == S.IDLE and u.check_error != "", u.check_error)
	info.build = 12
	_served["version.json"] = JSON.stringify(info).to_utf8_buffer()
	u._request_version()
	await _wait(u, [S.IDLE, S.AVAILABLE])
	_check("더 새 버전은 다시 알림", u.state == S.AVAILABLE and u.check_error == "")

	var zp := _dir.path_join("copy.zip")
	DirAccess.copy_absolute(zip_path, zp)
	_check("압축 풀기", UPDATER.unpack(zp, _dir.path_join("새 폴더"), info.sha256) == "" \
			and FileAccess.get_file_as_string(_dir.path_join("새 폴더/lib/new.dll")) == "새 부품" and not FileAccess.file_exists(zp))
	u.start()
	await _wait(u, [S.UNPACKING, S.FAILED])
	await create_timer(3.0).timeout
	_check("받고 풀어 둔 채 처음 화면을 기다림", u.state == S.UNPACKING \
			and FileAccess.get_file_as_string(_dir.path_join(UPDATER.WORK_DIR + "/new/BoundDuelist.exe")) == "새 게임", u.error)
	u.queue_free()
	u = _updater()
	u._request_version()
	await _wait(u, [S.AVAILABLE])
	var bad := zip.duplicate()
	bad[bad.size() / 2] ^= 0xFF
	_served[UPDATER.ZIP_NAME] = bad
	u.start()
	await _wait(u, [S.FAILED, S.RESTARTING])
	_check("깨진 파일은 쓰지 않음", u.state == S.FAILED and u.error.contains("온전"), u.error)
	_check("실패하면 받은 파일을 치움", not DirAccess.dir_exists_absolute(_dir.path_join(UPDATER.WORK_DIR)))
	_served.erase("version.json")
	u.start()
	await _wait(u, [S.FAILED, S.AVAILABLE])
	_check("인터넷이 안 되면 알려 줌", u.state == S.FAILED and u.error.contains("인터넷"), u.error)

	# 파일 바꾸기: 이름을 바꾼 exe 도 그 이름 그대로, 플레이어 파일은 그대로
	var game := _dir.path_join("바운드 듀얼리스트")
	_write(game.path_join("내 게임.exe"), "옛 게임")
	_write(game.path_join("CREDITS.txt"), "옛 글")
	_write(game.path_join("내 파일.txt"), "그대로")
	var ok: bool = UPDATER.swap_files(_dir.path_join("새 폴더"), game, "내 게임.exe")
	_check("파일 바꾸기", ok and FileAccess.get_file_as_string(game.path_join("내 게임.exe")) == "새 게임" \
			and FileAccess.get_file_as_string(game.path_join("CREDITS.txt")) == "새 글" \
			and FileAccess.get_file_as_string(game.path_join("lib/new.dll")) == "새 부품" \
			and FileAccess.get_file_as_string(game.path_join("내 파일.txt")) == "그대로")
	_check("찌꺼기 없음", UPDATER._list_files(game).size() == 4, str(UPDATER._list_files(game)))

	# 되돌리기: CREDITS.txt 자리에 폴더가 있어 바꿀 수 없으면 앞서 바꾼 exe 도 옛것으로
	var stuck := _dir.path_join("막힌 폴더")
	_write(stuck.path_join("BoundDuelist.exe"), "옛 게임")
	_write(stuck.path_join("CREDITS.txt/x"), "")
	ok = UPDATER.swap_files(_dir.path_join("새 폴더"), stuck, "BoundDuelist.exe")
	_check("안 되면 모두 되돌림", not ok and FileAccess.get_file_as_string(stuck.path_join("BoundDuelist.exe")) == "옛 게임" \
			and UPDATER._list_files(stuck).size() == 2, str(UPDATER._list_files(stuck)))

	UPDATER._remove_tree(_dir)
	_check("치우기", not DirAccess.dir_exists_absolute(_dir))
	print("UPDATE => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
