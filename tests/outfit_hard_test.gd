extends SceneTree
## 옷 단단한 장식(OutfitHard, 블렌더 모델) 점검: 모든 조각이 두 몸(남자·여자)에서 만들어지고
## 뼈 번호·무게가 바르며, 만드는 시간이 짧은지 (캐릭터 만들 때 멈춤 없게).
## 실행: godot --headless -s res://tests/outfit_hard_test.gd
func _initialize():
	var fails := []
	for bd in SkinModel.BASE_FILES.size():
		var base: Node3D = (load(SkinModel.BASE_FILES[bd]) as PackedScene).instantiate()
		var sk: Skeleton3D = base.find_children("*", "Skeleton3D", true, false)[0]
		var skin: Skin
		for c in sk.get_children():
			if c is MeshInstance3D and SkinModel.is_body_mesh(c.name):
				skin = c.skin
		var total_us := 0
		var tris := 0
		for key in OutfitHard.PIECES:
			var t0 := Time.get_ticks_usec()
			var m := OutfitHard.build(key, skin, sk, bd)
			total_us += Time.get_ticks_usec() - t0
			if m == null:
				fails.append("%d:%s 없음" % [bd, key])
				continue
			for si in m.get_surface_count():
				var a := m.surface_get_arrays(si)
				var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				for i in range(0, bones.size(), 4):
					var sum := ws[i] + ws[i + 1] + ws[i + 2] + ws[i + 3]
					if absf(sum - 1.0) > 0.01 or bones[i] < 0 or bones[i] >= skin.get_bind_count():
						fails.append("%d:%s 뼈 무게 %f" % [bd, key, sum])
						break
				if m.surface_get_name(si) == "":
					fails.append("%d:%s 재질 이름 없음" % [bd, key])
		print("OUTFIT_HARD body=%d pieces=%d tris=%d build=%.1fms" % [bd, OutfitHard.PIECES.size(), tris, total_us / 1000.0])
		base.free()
	print("OUTFIT_HARD => ", "OK" if fails.is_empty() else "FAIL", " ", fails)
	quit(0 if fails.is_empty() else 1)
