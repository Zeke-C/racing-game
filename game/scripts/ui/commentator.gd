class_name Commentator
extends Control
## 解说员跑马灯（像电报纸条）：一句一句打字出来。重要的话可以插队。

var font: Font
var queue: Array = []       # [[文字, 优先级]]
var current := ""
var shown := 0.0
var hold := 0.0
var _idle := 0.0


func say(text: String, priority: int = 1) -> void:
	# 优先级高的插到前面；同样的话不重复排队
	for q in queue:
		if q[0] == text:
			return
	if priority >= 3:
		queue.push_front([text, priority])
		if current != "" and hold < 0.0:
			hold = 0.0
	else:
		queue.append([text, priority])
	while queue.size() > 4:
		queue.pop_back()


func idle_time() -> float:
	return _idle


func _process(dt: float) -> void:
	if current == "" or (shown >= current.length() and hold <= 0.0):
		if not queue.is_empty():
			current = queue.pop_front()[0]
			shown = 0.0
			hold = 2.2
			_idle = 0.0
		else:
			_idle += dt
	if shown < current.length():
		shown += dt * 28.0
	else:
		hold -= dt
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("efe2c4"))
	draw_rect(Rect2(Vector2.ZERO, size), Pal.INK_SOFT, false, 3.0)
	var x := 8.0
	while x < size.x:
		draw_circle(Vector2(x, 6), 2.0, Color("b9a57d"))
		draw_circle(Vector2(x, size.y - 6), 2.0, Color("b9a57d"))
		x += 24.0
	draw_rect(Rect2(0, 0, 140, size.y), Pal.INK_SOFT)
	if font == null:
		return
	draw_string(font, Vector2(0, size.y * 0.5 + 8), "解说员", HORIZONTAL_ALIGNMENT_CENTER, 140, 20, Pal.PARCHMENT)
	var txt := current.substr(0, int(shown))
	draw_string(font, Vector2(156, size.y * 0.5 + 8), "「" + txt + ("」" if shown >= current.length() and current != "" else ""), HORIZONTAL_ALIGNMENT_LEFT, size.x - 170, 21, Pal.INK)
