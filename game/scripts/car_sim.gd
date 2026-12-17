class_name CarSim
extends RefCounted
## 车辆模拟（纯逻辑，不含画面）：驾驶、锅炉、零件耐久、装置、观众热度。
## 每帧由 main.gd 设置输入后调用 step(dt)，事件放进 events 供画面和 HUD 读取。

const G := 20.0
const MAX_PRESSURE := 100.0
const RED_LINE := 130.0

# ---------- 输入（每帧由外部设置） ----------
var in_throttle := false
var in_brake := false
var in_steer := 0.0
var in_shovel := false          # 本帧按下（连打）
var in_vent := false            # 按住
var in_device := [false, false, false]   # 本帧按下

# ---------- 状态 ----------
var track: Track
var s := 0.0
var lat := 0.0
var psi := 0.0                  # 相对赛道方向的偏角（向右为正）
var speed := 0.0
var y := 0.0
var vy := 0.0
var grounded := true
var air_time := 0.0
var air_in_crowd := false
var prev_slope := 0.0
var wheel_spin := 0.0

var coal := 50.0
var pressure := 55.0
var over_timer := 0.0
var stall := 0.0
var boost := 0.0
var wall_cd := 0.0
var cobble_wear := 0.0

var crowd := 0.0                # 观众热度 0–100
var tips := 0.0                 # 观众打赏（金币）
var crates_hit := 0
var explosions := 0
var crowd_air_done := false

var parts := {
	"boiler": {"name": "基础锅炉", "dur": 3, "max": 3},
	"wheels": {"name": "木轮", "dur": 3, "max": 3},
	"suspension": {"name": "基础弹簧", "dur": 3, "max": 3},
	"chassis": {"name": "木底盘", "dur": 3, "max": 3},
}
var devices: Array = []         # [{id, name, op, dur, max, heat}]
var events: Array = []          # [{type, ...}]

const DEVICE_DEFS := {
	"rocket": {"name": "小火箭", "op": "点按", "max": 3, "desc": "2 秒加速，耗 30 蒸汽"},
	"spring": {"name": "弹簧跳板", "op": "点按", "max": 3, "desc": "原地弹起，耗 12 蒸汽"},
	"ram": {"name": "铁撞角", "op": "被动", "max": 4, "desc": "撞开木箱不减速"},
}


func _init(t: Track, start_s: float, starting_device: String) -> void:
	track = t
	s = start_s
	y = track.height_at(s)
	add_device(starting_device)


func add_device(id: String) -> void:
	var d: Dictionary = DEVICE_DEFS[id]
	devices.append({"id": id, "name": d["name"], "op": d["op"], "desc": d["desc"],
		"dur": d["max"], "max": d["max"], "heat": 0.0})


func has_working(id: String) -> bool:
	for d in devices:
		if d["id"] == id and d["dur"] > 0:
			return true
	return false


## 零件效率：完好 1.0 / 受损 0.65 / 损坏 0.3
static func eff(p: Dictionary) -> float:
	if p["dur"] >= p["max"]:
		return 1.0
	if p["dur"] > 0:
		return 0.65
	return 0.3


static func state_of(p: Dictionary) -> String:
	if p["dur"] >= p["max"]:
		return "ok"
	if p["dur"] > 0:
		return "damaged"
	return "broken"


func damage(key: String, amount: int = 1, reason: String = "") -> void:
	var p: Dictionary = parts[key]
	if p["dur"] <= 0:
		return
	p["dur"] = maxi(0, p["dur"] - amount)
	events.append({"type": "damage", "part": p["name"], "state": state_of(p), "reason": reason})


func damage_device(d: Dictionary, reason: String) -> void:
	if d["dur"] <= 0:
		return
	d["dur"] -= 1
	events.append({"type": "damage", "part": d["name"], "state": state_of(d), "reason": reason})


func any_damaged() -> bool:
	for k in parts:
		if parts[k]["dur"] < parts[k]["max"]:
			return true
	for d in devices:
		if d["dur"] < d["max"]:
			return true
	return false


func add_crowd(amount: float) -> void:
	var mult := 2.0 if track.in_crowd_zone(s) else 1.0
	crowd = minf(100.0, crowd + amount * mult)


func heading() -> float:
	return track.heading_at(s) + psi


func speed_kmh() -> float:
	return absf(speed) * 3.6


# =====================================================================
func step(dt: float) -> void:
	_step_boiler(dt)
	_step_devices(dt)
	_step_drive(dt)
	_step_vertical(dt)
	_step_obstacles()
	_step_crowd(dt)
	in_shovel = false
	in_device = [false, false, false]


func _step_boiler(dt: float) -> void:
	coal = maxf(0.0, coal - 6.0 * dt)
	if in_shovel:
		coal = minf(100.0, coal + 9.0)
	pressure += coal * 0.32 * eff(parts["boiler"]) * dt
	if in_vent:
		pressure -= 45.0 * dt
	if in_throttle and stall <= 0.0:
		pressure -= 12.0 * dt
	pressure = clampf(pressure, 0.0, RED_LINE)
	if pressure > MAX_PRESSURE:
		over_timer += dt
		if over_timer > 1.5:
			_explode()
	else:
		over_timer = maxf(0.0, over_timer - dt * 2.0)
	stall = maxf(0.0, stall - dt)


func _explode() -> void:
	over_timer = 0.0
	pressure = 25.0
	coal = 10.0
	stall = 1.6
	explosions += 1
	speed *= 0.6
	add_crowd(20.0)
	events.append({"type": "explode"})
	damage("boiler", 1, "爆缸")


func _use_device(d: Dictionary) -> void:
	if d["dur"] <= 0:
		events.append({"type": "msg", "text": "%s 已损坏，无法使用" % d["name"]})
		return
	match d["id"]:
		"rocket":
			if pressure < 30.0:
				events.append({"type": "msg", "text": "蒸汽不够！快铲煤"})
				return
			pressure -= 30.0
			boost = 2.0
			events.append({"type": "rocket"})
			_heat_check(d, 60.0)
		"spring":
			if not grounded:
				return
			if pressure < 12.0:
				events.append({"type": "msg", "text": "蒸汽不够！快铲煤"})
				return
			pressure -= 12.0
			grounded = false
			vy = 9.0
			air_time = 0.0
			air_in_crowd = false
			events.append({"type": "jump"})
			_heat_check(d, 40.0)
		"ram":
			events.append({"type": "msg", "text": "铁撞角是被动装置，直接撞过去就行"})


## 装置过热还硬用 → 50% 几率受损
func _heat_check(d: Dictionary, add: float) -> void:
	if d["heat"] > 60.0 and randf() < 0.5:
		damage_device(d, "过热")
	d["heat"] = minf(100.0, d["heat"] + add)


func _step_devices(dt: float) -> void:
	for i in devices.size():
		var d: Dictionary = devices[i]
		d["heat"] = maxf(0.0, d["heat"] - 18.0 * dt)
		if i < in_device.size() and in_device[i]:
			_use_device(d)
	boost = maxf(0.0, boost - dt)


func _step_drive(dt: float) -> void:
	var wheels := eff(parts["wheels"])
	var susp := eff(parts["suspension"])
	var top := 24.0 * (0.55 + 0.45 * wheels) * (0.9 + 0.1 * eff(parts["chassis"]))
	var surf := track.surface_at(s)
	if surf == "cobble":
		top *= lerpf(0.72, 0.95, susp)
	var power := 1.0 if pressure > 8.0 else 0.25
	if stall > 0.0:
		power = 0.0

	var a := 0.0
	if in_throttle:
		if speed < top:
			a += 11.0 * power * (1.0 - maxf(speed, 0.0) / top) + 2.0 * power
		else:
			a -= (speed - top) * 1.5
	if boost > 0.0:
		a += 20.0 if speed < top + 10.0 else 0.0
	if in_brake:
		if speed > 0.5:
			a -= 24.0
		elif speed > -5.0:
			a -= 5.0
	if not in_throttle and not in_brake and boost <= 0.0:
		a -= signf(speed) * (2.5 + 0.01 * speed * speed)
	if speed > top + (10.0 if boost > 0.0 else 0.0):
		a -= (speed - top) * 0.8
	if grounded:
		a -= G * prev_slope * 0.5
	speed += a * dt
	if not in_throttle and not in_brake and absf(speed) < 0.3:
		speed = 0.0

	# 转向（只在地面上有效）
	if grounded and absf(speed) > 0.3:
		var rate := 1.9 * (0.6 + 0.4 * wheels) * clampf(1.25 - absf(speed) / 40.0, 0.55, 1.0)
		psi += in_steer * rate * dt * signf(speed) * minf(1.0, absf(speed) / 4.0)
		if absf(in_steer) < 0.1:
			psi = move_toward(psi, 0.0, 0.25 * dt)
	psi = clampf(psi, -1.2, 1.2)

	# 前进 + 赛道弯曲
	var h0 := track.heading_at(s)
	s += speed * cos(psi) * dt
	lat += speed * sin(psi) * dt
	s = clampf(s, 0.0, track.length - 0.01)
	psi -= track.heading_at(s) - h0
	wheel_spin += speed * dt / 0.55

	# 石板路高速行驶会磨损轮子
	if surf == "cobble" and grounded and speed > 17.0:
		cobble_wear += dt * (speed - 17.0) / 10.0 * (1.5 - susp)
		if cobble_wear >= 1.0:
			cobble_wear = 0.0
			damage("wheels", 1, "石板路颠簸")

	# 撞墙
	wall_cd = maxf(0.0, wall_cd - dt)
	var half := track.width * 0.5 - 1.0
	if absf(lat) > half:
		var side := signf(lat)
		lat = half * side
		var impact := speed * sin(psi) * side
		if impact > 0.0:
			psi = -psi * 0.3
			if impact > 3.0:
				speed *= 0.75
				events.append({"type": "wall"})
			if impact > 7.0 and wall_cd <= 0.0:
				wall_cd = 1.0
				damage("wheels", 1, "撞墙")


func _step_vertical(dt: float) -> void:
	var h := track.height_at(s)
	var slope := track.slope_at(s)
	if grounded:
		# 路面往下弯得比重力还快（坡顶、跳台边缘）→ 飞起来。与帧率无关。
		var bend := track.slope_at(s + 0.5) - track.slope_at(s - 0.5)
		var v := speed * cos(psi)
		if v > 6.0 and -bend * v * v > G:
			grounded = false
			vy = v * track.slope_at(s - 0.4)
			air_time = 0.0
			air_in_crowd = false
		else:
			y = h
			prev_slope = slope
	if not grounded:
		vy -= G * dt
		y += vy * dt
		air_time += dt
		if track.in_crowd_zone(s) and air_time > 0.3:
			air_in_crowd = true
		if y <= h:
			_land(h, slope)


func _land(h: float, slope: float) -> void:
	var impact := speed * slope - vy
	y = h
	grounded = true
	prev_slope = slope
	var limit := 13.0 * (0.7 + 0.5 * eff(parts["suspension"]))
	if air_time > 0.25:
		events.append({"type": "land", "air": air_time})
		add_crowd(air_time * 18.0)
		if air_in_crowd and not crowd_air_done:
			crowd_air_done = true
			events.append({"type": "objective", "id": "crowd_air"})
	if impact > limit:
		speed *= 0.8
		add_crowd(10.0)
		events.append({"type": "hard_landing"})
		damage("suspension", 1, "重落地")
		if parts["suspension"]["dur"] <= 0:
			damage("wheels", 1, "重落地")
	vy = 0.0


func _step_obstacles() -> void:
	var h := track.height_at(s)
	for o in track.obstacles:
		if not o["alive"]:
			continue
		var ds: float = o["s"] - s
		if ds < -2.0 or ds > 2.0:
			continue
		var dl: float = absf(o["lat"] - lat)
		if absf(ds) < 1.8 and dl < 1.7 and y - h < 1.2:
			o["alive"] = false
			if has_working("ram"):
				speed *= 0.92
				add_crowd(6.0)
				events.append({"type": "smash", "s": o["s"], "lat": o["lat"]})
			else:
				speed *= 0.35
				crates_hit += 1
				events.append({"type": "crash", "s": o["s"], "lat": o["lat"]})
				damage("chassis", 1, "撞到木箱")
		elif ds < 0.0 and not o.get("passed", false):
			o["passed"] = true
			if dl < 3.2 and speed > 12.0:
				add_crowd(8.0)
				events.append({"type": "near_miss"})


func _step_crowd(dt: float) -> void:
	if not grounded:
		add_crowd(10.0 * dt)
	crowd = maxf(0.0, crowd - 4.0 * dt)
	tips = minf(80.0, tips + crowd / 100.0 * 3.5 * dt)
