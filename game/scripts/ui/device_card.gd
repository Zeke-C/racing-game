class_name DeviceCard
extends Control
## 右侧装置卡：按键、名称、操作方式、过热条、耐久格。

var key := "J"
var device: Dictionary = {}
var font: Font
var flash := 0.0
var locked := false


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var empty := device.is_empty()
	draw_rect(rect, Pal.PARCHMENT_DARK if not empty else Color(Pal.PARCHMENT_DARK, 0.4))
	draw_rect(rect, Pal.INK_SOFT, false, 2.0)
	# 按键帽
	var kc := Rect2(8, 8, 52, 52)
	draw_rect(kc, Pal.IRON if flash <= 0.0 else Pal.BRASS)
	draw_rect(kc, Pal.BRASS, false, 2.0)
	if font:
		draw_string(font, kc.position + Vector2(0, 38), key, HORIZONTAL_ALIGNMENT_CENTER, 52, 30, Pal.PARCHMENT)
	if empty:
		if font:
			draw_string(font, Vector2(72, 40), "（需要更好的底盘）" if locked else "（空槽）", HORIZONTAL_ALIGNMENT_LEFT, -1, 16 if locked else 18, Pal.INK_SOFT)
		return
	var broken: bool = device["dur"] <= 0
	if font:
		draw_string(font, Vector2(72, 28), device["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Pal.DANGER if broken else Pal.INK)
		draw_string(font, Vector2(72, 52), "%s · %s" % [device["op"], device["desc"]], HORIZONTAL_ALIGNMENT_LEFT, size.x - 80, 13, Pal.INK_SOFT)
	# 过热条
	var hb := Rect2(72, 62, size.x - 150, 8)
	draw_rect(hb, Color(0, 0, 0, 0.15))
	var heat: float = device["heat"]
	draw_rect(Rect2(hb.position, Vector2(hb.size.x * heat / 100.0, hb.size.y)), Pal.DANGER if heat > 60.0 else Pal.WARN)
	# 耐久格
	PartPips.draw_pips(self, Vector2(size.x - 70, 60), device["dur"], device["max"])
	if broken and font:
		draw_string(font, Vector2(size.x - 80, 28), "损坏", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Pal.DANGER)
