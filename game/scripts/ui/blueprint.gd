class_name Blueprint
extends Control
## 左侧“我的车”蓝图：俯视示意图，零件按耐久上色，另列耐久格。

var sim: CarSim
var font: Font


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Pal.BLUEPRINT)
	# 网格
	var grid := Color(1, 1, 1, 0.08)
	for x in range(0, int(size.x), 20):
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid)
	for y in range(0, int(size.y), 20):
		draw_line(Vector2(0, y), Vector2(size.x, y), grid)
	draw_rect(rect, Pal.BRASS, false, 3.0)
	if sim == null:
		return
	var line := Color("d8e6f0")
	var cx := size.x * 0.5
	var top := 40.0
	# 车身
	var body := Rect2(cx - 50, top + 30, 100, 170)
	var chassis_col := PartPips.color_for(sim.parts["chassis"]["dur"], sim.parts["chassis"]["max"])
	draw_rect(body, Color(chassis_col, 0.25))
	draw_rect(body, line, false, 2.0)
	# 轮子
	var wc := PartPips.color_for(sim.parts["wheels"]["dur"], sim.parts["wheels"]["max"])
	for p in [Vector2(-72, 50), Vector2(52, 50), Vector2(-72, 150), Vector2(52, 150)]:
		var r := Rect2(Vector2(cx, top) + p, Vector2(20, 44))
		draw_rect(r, Color(wc, 0.5))
		draw_rect(r, line, false, 2.0)
	# 悬挂（连杆）
	var sc := PartPips.color_for(sim.parts["suspension"]["dur"], sim.parts["suspension"]["max"])
	draw_line(Vector2(cx - 52, top + 72), Vector2(cx + 52, top + 72), sc, 3.0)
	draw_line(Vector2(cx - 52, top + 172), Vector2(cx + 52, top + 172), sc, 3.0)
	# 锅炉
	var bc := PartPips.color_for(sim.parts["boiler"]["dur"], sim.parts["boiler"]["max"])
	draw_circle(Vector2(cx, top + 145), 26, Color(bc, 0.45))
	draw_arc(Vector2(cx, top + 145), 26, 0, TAU, 32, line, 2.0)
	# 座位
	draw_rect(Rect2(cx - 30, top + 70, 60, 30), line, false, 1.5)
	# 装置
	for d in sim.devices:
		var dc := PartPips.color_for(d["dur"], d["max"])
		match d["id"]:
			"rocket":
				draw_rect(Rect2(cx - 12, top + 200, 24, 34), Color(dc, 0.5))
				draw_rect(Rect2(cx - 12, top + 200, 24, 34), line, false, 2.0)
			"ram":
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 50, top + 30), Vector2(cx + 50, top + 30), Vector2(cx, top + 4)]), Color(dc, 0.5))
			"spring":
				for i in 5:
					draw_arc(Vector2(cx, top + 110), 12 + i * 4, 0, TAU, 20, Color(dc, 0.6), 1.5)
	if font:
		draw_string(font, Vector2(10, 22), "蓝图 No.1 · 蒸汽一号", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, line)
