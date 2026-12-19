class_name StandingsBoard
extends Control
## 翻牌式名次板（黄铜框）：名次、选手、差距秒数。名次变动时那一格会“翻”一下。

var rows: Array = []        # [{num, name, gap, color, me}]
var font: Font
var _flip := {}             # 名字 → 翻牌剩余时间
var _last_order: Array = []


func set_rows(r: Array) -> void:
	var order := r.map(func(x): return x["name"])
	for i in order.size():
		if i >= _last_order.size() or _last_order[i] != order[i]:
			_flip[order[i]] = 0.35
	_last_order = order
	rows = r


func _process(dt: float) -> void:
	for k in _flip.keys():
		_flip[k] -= dt
		if _flip[k] <= 0.0:
			_flip.erase(k)
	queue_redraw()


func _draw() -> void:
	if font == null:
		return
	var w := size.x
	draw_rect(Rect2(Vector2.ZERO, size), Color("2a1e14"))
	draw_rect(Rect2(Vector2.ZERO, size), Pal.BRASS, false, 5.0)
	draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), Color(Pal.BRASS, 0.4), false, 1.0)
	draw_string(font, Vector2(0, 28), "— 名 次 —", HORIZONTAL_ALIGNMENT_CENTER, w, 18, Pal.BRASS)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var y := 42.0 + i * 30.0
		var flip: float = _flip.get(r["name"], 0.0)
		var squash := absf(cos(flip / 0.35 * PI)) if flip > 0.0 else 1.0
		_cell(Rect2(12, y, 28, 26), str(i + 1), Color("ffcf7a"), squash, true)
		draw_rect(Rect2(46, y + 4, 8, 18), r["color"])
		_cell(Rect2(58, y, w - 58 - 96, 26), "%d  %s" % [r["num"], r["name"]], Color("fff4d6") if r["me"] else Color("e9dcb8"), squash, false)
		_cell(Rect2(w - 90, y, 78, 26), r["gap"], Color("ffcf7a"), squash, true)
		if r["me"]:
			draw_rect(Rect2(10, y - 2, w - 20, 30), Pal.DANGER, false, 2.0)


func _cell(rect: Rect2, text: String, col: Color, squash: float, center: bool) -> void:
	draw_rect(rect, Color("120c08"))
	draw_line(rect.position + Vector2(0, rect.size.y * 0.5), rect.position + Vector2(rect.size.x, rect.size.y * 0.5), Color("2a1e14"), 1.0)
	var h := rect.size.y * squash
	var r2 := Rect2(rect.position.x, rect.position.y + (rect.size.y - h) * 0.5, rect.size.x, h)
	if squash > 0.3:
		draw_string(font, Vector2(r2.position.x + (0 if center else 6), rect.position.y + 19), text,
			HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - (0 if center else 6), 16, col)
