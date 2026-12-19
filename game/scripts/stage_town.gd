class_name StageTown
extends RefCounted
## 第 1 段：城镇·出发日（教学段）
## 路线：起点广场 → 石板路大街 → 右转进市集（木箱）→ 上坡 → 钟楼广场（观众区、小跳台）
##       → 石拱桥（观众区，可腾空）→ 下坡 → 城门终点


static func build_track() -> Track:
	var t := Track.new()
	var segments := [
		{"len": 60},                 # 0–60     起点广场
		{"len": 100},                # 60–160   石板路大街
		{"len": 31, "turn": 90},     # 160–191  右转 90°
		{"len": 120},                # 191–311  市集窄巷（木箱）
		{"len": 31, "turn": -60},    # 311–342  左弯
		{"len": 80},                 # 342–422  上坡
		{"len": 21, "turn": -30},    # 422–443  左弯
		{"len": 100},                # 443–543  钟楼广场（石板路、观众区）
		{"len": 24, "turn": 45},     # 543–567  右弯
		{"len": 140},                # 567–707  石拱桥
		{"len": 21, "turn": -20},    # 707–728  左弯
		{"len": 90},                 # 728–818  下坡出城门
	]
	var heights := [
		[0, 0.0], [342, 0.0], [422, 4.0],
		[470, 4.0], [477, 5.2], [478, 4.0],          # 广场小跳台
		[590, 4.0], [604, 6.6], [618, 4.0],          # 石拱桥
		[700, 4.0], [770, 0.0], [818, 0.0],
	]
	t.build(segments, heights)
	t.surfaces = [
		{"from": 60, "to": 160, "type": "cobble"},
		{"from": 443, "to": 543, "type": "cobble"},
		{"from": 590, "to": 618, "type": "bridge"},
	]
	t.crowd_zones = [
		{"from": 443, "to": 543},
		{"from": 585, "to": 625},
	]
	t.stand_zones = [{"from": 0, "to": 50}] + t.crowd_zones + [{"from": 770, "to": 818}]
	# 4 条车道：L1 = -5.25, L2 = -1.75, L3 = 1.75, L4 = 5.25
	var L1 := -5.25
	var L2 := -1.75
	var L3 := 1.75
	var L4 := 5.25
	var crates := [
		[120, L4], [140, L1],
		[205, L2], [212, L3], [226, L1], [226, L4], [240, L2], [240, L3],
		[255, L4], [262, L1], [272, L2], [280, L3], [280, L4], [292, L1], [300, L3],
		[520, L1], [530, L4],
	]
	for c in crates:
		t.obstacles.append({"s": float(c[0]), "lat": float(c[1]), "alive": true})
	return t


static func info() -> Dictionary:
	return {
		"name": "第 1 段 · 城镇·出发日",
		"start_s": 8.0,
		"finish_s": 805.0,
		"tower_s": 500.0,
		"tower_deadline": 30.0,
		"objectives": [
			{"id": "tower", "text": "钟楼敲钟前通过广场（30 秒内）", "reward": 100, "main": true},
			{"id": "no_crate", "text": "不撞任何木箱", "reward": 30},
			{"id": "no_boom", "text": "全程不爆缸", "reward": 30},
			{"id": "crowd_air", "text": "在观众区腾空", "reward": 20},
		],
	}
