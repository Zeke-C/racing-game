class_name PartPips
extends RefCounted
## 画耐久格：绿 = 完好，黄 = 受损，红 = 损坏


static func color_for(dur: int, mx: int) -> Color:
	if dur >= mx:
		return Pal.OK
	if dur > 0:
		return Pal.WARN
	return Pal.DANGER


static func draw_pips(ci: CanvasItem, pos: Vector2, dur: int, mx: int, w: float = 14.0) -> void:
	var col := color_for(dur, mx)
	for i in mx:
		var r := Rect2(pos + Vector2(i * (w + 3), 0), Vector2(w, 10))
		if i < dur:
			ci.draw_rect(r, col)
		else:
			ci.draw_rect(r, Color(0, 0, 0, 0.12))
		ci.draw_rect(r, Pal.INK_SOFT, false, 1.0)
	if dur <= 0:
		ci.draw_rect(Rect2(pos, Vector2(mx * (w + 3) - 3, 10)), Pal.DANGER, false, 2.0)
