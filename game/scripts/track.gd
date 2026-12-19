class_name Track
extends RefCounted
## 赛道数据：平面路径（每 1 米一个点）+ 高度曲线 + 地面类型 + 障碍物。
## 赛道坐标：s = 沿赛道的距离（米），lat = 横向偏移（向右为正）。

const STEP := 1.0

var points := PackedVector2Array()     # 平面位置 (x, z)
var headings := PackedFloat32Array()   # 朝向角，0 = 朝 -Z（北），向右转为正
var length := 0.0
var width := 14.0
var height_keys: Array = []            # [[s, h], ...]，按 s 递增
var surfaces: Array = []               # [{from, to, type}]
var crowd_zones: Array = []            # [{from, to}] 观众区（打赏 ×2、腾空目标）
var stand_zones: Array = []            # [{from, to}] 有看台的地方（含起点、终点）
var obstacles: Array = []              # [{s, lat, alive}]


func build(segments: Array, heights: Array) -> void:
	var pos := Vector2.ZERO
	var heading := 0.0
	points = PackedVector2Array([pos])
	headings = PackedFloat32Array([heading])
	for seg in segments:
		var n: int = int(seg["len"])
		var turn: float = deg_to_rad(float(seg.get("turn", 0.0)))
		var dh := turn / n
		for i in n:
			heading += dh * 0.5
			pos += Vector2(sin(heading), -cos(heading)) * STEP
			heading += dh * 0.5
			points.append(pos)
			headings.append(heading)
	length = float(points.size() - 1) * STEP
	height_keys = heights


func _index(s: float) -> Array:
	var f := clampf(s, 0.0, length - 0.001) / STEP
	var i := int(f)
	return [i, f - i]


func point_at(s: float) -> Vector2:
	var r := _index(s)
	return points[r[0]].lerp(points[r[0] + 1], r[1])


func heading_at(s: float) -> float:
	var r := _index(s)
	return lerpf(headings[r[0]], headings[r[0] + 1], r[1])


func height_at(s: float) -> float:
	if height_keys.is_empty():
		return 0.0
	if s <= height_keys[0][0]:
		return height_keys[0][1]
	for i in range(1, height_keys.size()):
		var a: Array = height_keys[i - 1]
		var b: Array = height_keys[i]
		if s <= b[0]:
			var t: float = (s - a[0]) / maxf(b[0] - a[0], 0.001)
			return lerpf(a[1], b[1], t)
	return height_keys[-1][1]


func slope_at(s: float) -> float:
	return (height_at(s + 0.25) - height_at(s - 0.25)) / 0.5


func right_at(s: float) -> Vector2:
	var h := heading_at(s)
	return Vector2(cos(h), sin(h))


func forward3(s: float) -> Vector3:
	var h := heading_at(s)
	return Vector3(sin(h), 0.0, -cos(h))


## 赛道坐标 → 世界坐标
func world_pos(s: float, lat: float, y: float) -> Vector3:
	var p := point_at(s) + right_at(s) * lat
	return Vector3(p.x, y, p.y)


func surface_at(s: float) -> String:
	for z in surfaces:
		if s >= z["from"] and s < z["to"]:
			return z["type"]
	return "dirt"


func in_crowd_zone(s: float) -> bool:
	for z in crowd_zones:
		if s >= z["from"] and s < z["to"]:
			return true
	return false
