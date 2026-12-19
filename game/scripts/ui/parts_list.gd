class_name PartsList
extends Control
## 左侧零件清单：槽位、零件名、状态、耐久格。

const SLOTS := [["boiler", "锅炉"], ["wheels", "轮子"], ["suspension", "悬挂"], ["chassis", "底盘"]]
const STATE_TEXT := {"ok": "完好", "damaged": "受损", "broken": "损坏"}
var sim: CarSim
var font: Font


func _draw() -> void:
	if sim == null or font == null:
		return
	var y := 4.0
	draw_string(font, Vector2(0, y + 18), "固定槽", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Pal.INK_SOFT)
	y += 30
	for slot in SLOTS:
		var p: Dictionary = sim.parts[slot[0]]
		_row(y, slot[1], p)
		y += 34
	y += 8
	var n := sim.device_slots()
	draw_string(font, Vector2(0, y + 18), "装置槽（%d / %d）" % [sim.devices.size(), n], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Pal.INK_SOFT)
	y += 30
	var keys := ["J", "K", "L", "U", "I"]
	for i in n:
		if i < sim.devices.size():
			_row(y, keys[i], sim.devices[i])
		else:
			draw_string(font, Vector2(0, y + 20), keys[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Pal.INK_SOFT)
			draw_string(font, Vector2(56, y + 20), "（空）", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Pal.INK_SOFT, 0.6))
		y += 34


func _row(y: float, slot_name: String, p: Dictionary) -> void:
	var st := CarSim.state_of(p)
	draw_line(Vector2(0, y + 30), Vector2(size.x, y + 30), Color(Pal.INK_SOFT, 0.25))
	draw_string(font, Vector2(0, y + 20), slot_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Pal.INK_SOFT)
	draw_string(font, Vector2(56, y + 20), p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Pal.INK)
	draw_string(font, Vector2(size.x - 150, y + 20), STATE_TEXT[st], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PartPips.color_for(p["dur"], p["max"]))
	PartPips.draw_pips(self, Vector2(size.x - 100, y + 10), p["dur"], p["max"], 18.0)
