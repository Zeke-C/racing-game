class_name ProfileStrip
extends Control
## 高度剖面条：显示前方 160 米的起伏、木箱、观众区、钟楼、终点。

const AHEAD := 160.0
const BEHIND := 15.0
var track: Track
var info: Dictionary
var car_s := 0.0
var car_y := 0.0
var font: Font


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.PARCHMENT, 0.88))
	draw_rect(Rect2(Vector2.ZERO, size), Pal.INK_SOFT, false, 2.0)
	if track == null:
		return
	var s0 := car_s - BEHIND
	var span := AHEAD + BEHIND
	var base := size.y - 12.0
	var scale_y := 7.0
	var to_x := func(s: float) -> float: return (s - s0) / span * size.x
	# 观众区底色
	for z in track.crowd_zones:
		var xa: float = to_x.call(z["from"])
		var xb: float = to_x.call(z["to"])
		if xb > 0 and xa < size.x:
			draw_rect(Rect2(maxf(xa, 0), 0, minf(xb, size.x) - maxf(xa, 0), size.y), Color(Pal.BRASS, 0.25))
	# 地形线
	var pts := PackedVector2Array()
	var x := 0.0
	while x <= size.x:
		var s := s0 + x / size.x * span
		pts.append(Vector2(x, base - track.height_at(s) * scale_y))
		x += 4.0
	var poly := pts.duplicate()
	poly.append(Vector2(size.x, size.y))
	poly.append(Vector2(0, size.y))
	draw_colored_polygon(poly, Color(Pal.WOOD, 0.35))
	draw_polyline(pts, Pal.INK, 2.0)
	# 石板路
	for z in track.surfaces:
		if z["type"] != "cobble":
			continue
		var xa: float = to_x.call(z["from"])
		var xb: float = to_x.call(z["to"])
		if xb > 0 and xa < size.x:
			draw_line(Vector2(maxf(xa, 0), size.y - 4), Vector2(minf(xb, size.x), size.y - 4), Color("766d64"), 5.0)
	# 木箱
	for o in track.obstacles:
		if not o["alive"]:
			continue
		var ox: float = to_x.call(o["s"])
		if ox > 0 and ox < size.x:
			var oy := base - track.height_at(o["s"]) * scale_y
			draw_rect(Rect2(ox - 4, oy - 9, 8, 8), Color("9a6b3c"))
	# 钟楼、终点
	var tx: float = to_x.call(info["tower_s"])
	if tx > 0 and tx < size.x:
		draw_rect(Rect2(tx - 3, 6, 6, base - 6 - track.height_at(info["tower_s"]) * scale_y), Color("b5683f"))
		if font:
			draw_string(font, Vector2(tx + 6, 20), "钟楼", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Pal.INK)
	var fx: float = to_x.call(info["finish_s"])
	if fx > 0 and fx < size.x:
		draw_line(Vector2(fx, 4), Vector2(fx, size.y), Pal.DANGER, 3.0)
		if font:
			draw_string(font, Vector2(fx + 6, 20), "终点", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Pal.DANGER)
	# 车
	var cx: float = to_x.call(car_s)
	draw_circle(Vector2(cx, base - car_y * scale_y - 5), 6, Pal.PLAYER)
	if font:
		draw_string(font, Vector2(8, 16), "前方地形", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Pal.INK_SOFT)
