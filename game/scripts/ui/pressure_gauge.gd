class_name PressureGauge
extends Control
## 蒸汽压力表：0–130，100 以上是红区，超压时闪烁。

var pressure := 50.0
var coal := 50.0
var over := 0.0
var font: Font


func _draw() -> void:
	var c := size * 0.5 + Vector2(0, 14)
	var r := minf(size.x, size.y) * 0.42
	var a0 := deg_to_rad(150.0)
	var a1 := deg_to_rad(390.0)
	draw_circle(c, r + 14, Pal.INK_SOFT)
	draw_circle(c, r + 9, Pal.BRASS)
	draw_circle(c, r + 2, Color("f4ecd6"))
	# 色区
	var zones := [[0.0, 30.0, Pal.WARN], [30.0, 100.0, Pal.OK], [100.0, 130.0, Pal.DANGER]]
	for z in zones:
		var za := lerpf(a0, a1, z[0] / 130.0)
		var zb := lerpf(a0, a1, z[1] / 130.0)
		draw_arc(c, r - 8, za, zb, 24, z[2], 10.0)
	# 刻度
	for i in range(0, 131, 10):
		var a := lerpf(a0, a1, i / 130.0)
		var d := Vector2(cos(a), sin(a))
		var long := i % 50 == 0
		draw_line(c + d * (r - 16), c + d * (r - (30 if long else 22)), Pal.INK, 3.0 if long else 1.5)
		if long and font:
			draw_string(font, c + d * (r - 46) - Vector2(20, -6), str(i), HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Pal.INK)
	# 指针
	var shake := randf_range(-0.02, 0.02) if pressure > 100.0 else 0.0
	var pa := lerpf(a0, a1, clampf(pressure, 0.0, 130.0) / 130.0) + shake
	var pd := Vector2(cos(pa), sin(pa))
	draw_line(c, c + pd * (r - 14), Pal.DANGER, 4.0)
	draw_circle(c, 9, Pal.INK)
	if font:
		draw_string(font, c + Vector2(-60, r * 0.5), "蒸汽压力", HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Pal.INK)
		draw_string(font, c + Vector2(-60, r * 0.5 + 26), "%d" % int(pressure), HORIZONTAL_ALIGNMENT_CENTER, 120, 26, Pal.INK)
	# 超压警告
	if over > 0.0 and int(Time.get_ticks_msec() / 150) % 2 == 0:
		draw_arc(c, r + 12, 0, TAU, 48, Pal.DANGER, 6.0)
		if font:
			draw_string(font, Vector2(0, 24), "超压！按 Q 泄压", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Pal.DANGER)
