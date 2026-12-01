extends SceneTree
## 만든 사람·사용 허가 글을 텍스트 파일로 쓴다 (Windows zip 에 CREDITS.txt 로 함께 넣기).
## 쓰는 법: godot --headless -s res://tools/write_credits.gd -- out=build/windows/CREDITS.txt

const CREDITS := preload("res://scripts/credits.gd")


func _init() -> void:
	var out := "CREDITS.txt"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		push_error("못 씀: " + out)
		quit(1)
		return
	var text: String = CREDITS.full_text()
	f.store_string(text.replace("\n", "\r\n"))   # 윈도 메모장에서도 줄이 맞게
	f.close()
	print("CREDITS => OK (%d 글자, %s)" % [text.length(), out])
	quit()
