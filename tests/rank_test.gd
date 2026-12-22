extends SceneTree
## 빠른 대전 점검 (인터넷 없이): 실력 점수 계산, 등급, 찾는 범위가 시간에 따라 넓어지는지,
## 두 사람이 서로 동시에 묻지 않는지 (앞자리에만 묻는다).
## 실행: godot --headless -s res://tests/rank_test.gd   → "RANK => OK"

var _fail := []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail.append(what)


func _initialize() -> void:
	# 점수: 비슷한 상대를 이기면 오르고, 강한 상대를 이기면 더 많이, 배치 경기는 크게
	var even := Rank.delta_for(true, 1000, 1000, 10)
	var upset := Rank.delta_for(true, 1000, 1300, 10)
	var placing := Rank.delta_for(true, 1000, 1000, 0)
	var lose_weak := Rank.delta_for(false, 1300, 1000, 10)
	_check(even == 12, "even win %d" % even)
	_check(upset > even, "upset %d" % upset)
	_check(placing > even, "placement %d" % placing)
	_check(lose_weak < -15, "lose to weaker %d" % lose_weak)
	_check(Rank.delta_for(true, 2000, 100, 10) >= 1, "win always >= 1")
	_check(Rank.band(1000) == 1 and Rank.band(900) == 0 and Rank.band(1250) == 3, "bands")

	# 찾는 범위: 골드(2) 0번 자리
	var r := NetRoom.new()
	r.band = 2
	r._slot = 0
	r.search_time = 0.0
	_check(r.quick_targets().is_empty(), "first in band asks nobody at start")
	r.search_time = NetRoom.WIDEN_NEAR + 0.1
	var near := r.quick_targets()
	_check(near.size() == NetRoom.SLOTS and NetRoom.slot_id(1, 0) in near, "widen to band below: %s" % [near])
	r.search_time = NetRoom.WIDEN_ALL + 0.1
	_check(r.quick_targets().size() == NetRoom.SLOTS * 2 and NetRoom.slot_id(0, 2) in r.quick_targets(), "widen to all")
	# 같은 등급 뒷자리(1번)는 시작하자마자 0번에게 묻는다
	r._slot = 1
	r.search_time = 0.0
	_check(r.quick_targets() == [NetRoom.slot_id(2, 0)], "slot 1 asks slot 0")
	# 아무 둘이나 골라도 한쪽만 다른 쪽에게 묻는다 (서로 동시에 묻지 않는다)
	var a := NetRoom.new()
	var b := NetRoom.new()
	for ba in Rank.BANDS.size():
		for sa in NetRoom.SLOTS:
			for bb in Rank.BANDS.size():
				for sb in NetRoom.SLOTS:
					if ba == bb and sa == sb:
						continue
					a.band = ba; a._slot = sa; a.search_time = 99.0
					b.band = bb; b._slot = sb; b.search_time = 99.0
					var ab: bool = NetRoom.slot_id(bb, sb) in a.quick_targets()
					var ba_: bool = NetRoom.slot_id(ba, sa) in b.quick_targets()
					if ab == ba_:
						_fail.append("pair %d/%d - %d/%d asks both or neither" % [ba, sa, bb, sb])
	r.free(); a.free(); b.free()
	# 화면 글: 찾는 범위
	_check(HUD_TEXT.search_phase(0.0, 1150).begins_with("같은 등급"), "phase text start")
	_check(HUD_TEXT.search_phase(20.0, 1150).begins_with("모든"), "phase text all")
	print("RANK even=%d upset=%d placing=%d lose_weak=%d  => %s %s" % [even, upset, placing, lose_weak, "OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)


const HUD_TEXT := preload("res://scripts/hud.gd")
