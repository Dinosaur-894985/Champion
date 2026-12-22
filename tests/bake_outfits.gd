extends SceneTree
## 우리만의 옷 조각 메시를 미리 구워 assets/outfits/ 에 저장한다 (게임에서 만들면 처음 한 번 0.5초쯤 멈춘다).
## OutfitGear 의 조각 표나 자르는 법을 바꾸면 다시 실행: godot --headless -s res://tests/bake_outfits.gd
func _initialize():
	OutfitGear.use_baked = false
	var dir := DirAccess.open(OutfitGear.BAKED_DIR)
	for f in dir.get_files():
		if f.ends_with(".res"):
			dir.remove(f)
	var n := 0
	var bytes := 0
	# 몸 모양마다 (0 남자, 1 여자: 앞에 f_)
	for bd in SkinModel.BASE_FILES.size():
		var sm := SkinModel.new()
		sm.body = bd
		root.add_child(sm)
		var base: Node3D = (load(SkinModel.BASE_FILES[bd]) as PackedScene).instantiate()
		sm.add_child(base)
		sm.skeleton = base.find_children("*", "Skeleton3D", true, false)[0]
		var body: MeshInstance3D
		for c in sm.skeleton.get_children():
			if c is MeshInstance3D and SkinModel.is_body_mesh(c.name):
				body = c
		for sp in OutfitGear.all_parts():
			for pc in OutfitGear.pieces(sp[0], sp[1]):
				var mesh := OutfitGear.build_piece(pc, body.mesh, body.skin, sm)
				if mesh == null:
					print("EMPTY ", pc.key)
					continue
				var path: String = OutfitGear.BAKED_DIR + OutfitGear.baked_key(pc.key, bd) + ".res"
				ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
				n += 1
				bytes += FileAccess.get_file_as_bytes(path).size()
	print("BAKED %d pieces, %d KB" % [n, bytes / 1024])
	quit()
