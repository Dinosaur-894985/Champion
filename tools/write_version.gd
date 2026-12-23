extends SceneTree
## 게임 안 업데이트가 읽는 version.json 을 쓴다 (scripts/update/updater.gd).
## 쓰는 법: NOTES="바뀐 점" godot --headless -s res://tools/write_version.gd -- build=130 zip=BoundDuelist-Windows.zip out=version.json


func _init() -> void:
	var opt := {}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var zip := FileAccess.open(opt.zip, FileAccess.READ)
	# 합친 PR 제목 한 줄. 뒤의 (#번호)는 뺀다
	var notes := OS.get_environment("NOTES").get_slice("\n", 0).strip_edges()
	notes = RegEx.create_from_string("\\s*\\(#\\d+\\)$").sub(notes, "")
	if notes.length() > 40:   # 알림 한 줄에 들어가게
		notes = notes.left(39) + "…"
	var info := {"build": int(opt.build), "size": zip.get_length(), "sha256": FileAccess.get_sha256(opt.zip), "notes": notes}
	var out := FileAccess.open(opt.out, FileAccess.WRITE)
	out.store_string(JSON.stringify(info, "  ") + "\n")
	out.close()
	print("VERSION => OK ", info)
	quit()
