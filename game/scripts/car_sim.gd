class_name CarSim
extends RefCounted
## 车辆模拟（纯逻辑，不含画面）：驾驶、锅炉、零件耐久、装置、观众热度。
## 每帧由 main.gd 设置输入后调用 step(dt)，事件放进 events 供画面和 HUD 读取。
##
## 操作模型（v0.6）：
## - 车子自己往前开，过急弯会自己减速；玩家只用 A/D 左右移动（按住移动，放开就停）
## - 锅炉压力自己往上涨，用装置把它“花掉”；满了不花就爆缸
## - 空格 = 拉汽笛：放掉蒸汽，观众喜欢（在观众区效果加倍）

const G := 20.0
const MAX_PRESSURE := 100.0
const RED_LINE := 120.0
const LANE_W := 3.5

# ---------- 输入（每帧由外部设置） ----------
var in_steer := 0.0             # 按住 A / D：-1 左 ~ +1 右
var ghost := false             # 对手车：不撞箱、不管锅炉、不算打赏
var speed_mult := 1.0
var auto_drive := true          # 自动往前开（结束时关掉，车会慢慢停下）
var in_whistle := false         # 按住
var in_device := [false, false, false, false, false]   # 本帧按下
var in_held := [false, false, false, false, false]     # 按住中

# ---------- 状态 ----------
var track: Track
var s := 0.0
var lat := 0.0
var lat_vel := 0.0              # 横向速度（平滑加减速，不会一下子跳过去）
var psi := 0.0                  # 车头相对赛道方向的偏角（画面用）
var steer_visual := 0.0
var speed := 0.0
var y := 0.0
var vy := 0.0
var grounded := true
var air_time := 0.0
var air_in_crowd := false
var prev_slope := 0.0
var wheel_spin := 0.0
var skid := 0.0                 # 弯道太快时 > 0

var pressure := 60.0
var over_timer := 0.0
var stall := 0.0
var boost := 0.0
var boost_top := 10.0            # 这次加速能多冲多快（m/s）
var whistling := false
var wall_cd := 0.0
var cobble_wear := 0.0

var crowd := 0.0                # 观众热度 0–100
var tips := 0.0                 # 观众打赏（金币）
var crates_hit := 0
var explosions := 0
var crowd_air_done := false

var parts := {
	"boiler": PartsDB.make("boiler_basic"),
	"wheels": PartsDB.make("wheels_wood"),
	"suspension": PartsDB.make("susp_basic"),
	"chassis": PartsDB.make("chassis_wood"),
}
var gliding := false
var repair_t := 0.0
var repairs_left := 2
var firework_t := 0.0
var devices: Array = []         # [{id, name, op, dur, max, heat}]
var events: Array = []          # [{type, ...}]

func _init(t: Track, start_s: float, starting_devices: Array) -> void:
	track = t
	s = start_s
	y = track.height_at(s)
	lat = 0.0
	for id in starting_devices:
		add_device(id)


func add_device(id: String) -> void:
	devices.append(PartsDB.make(id))


## 用车库里的配置建车（零件的损坏会带到下一段）
func load_loadout(lo: Dictionary) -> void:
	parts = (lo["parts"] as Dictionary).duplicate(true)
	devices = (lo["devices"] as Array).duplicate(true)
	for d in devices:
		d["heat"] = 0.0


func pid(slot: String) -> String:
	return parts[slot]["id"]


func device_slots() -> int:
	return int(PartsDB.info(pid("chassis"))["slots"])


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


func top_speed() -> float:
	var m := 1.0
	match pid("boiler"):
		"boiler_high": m *= 1.08
	match pid("wheels"):
		"wheels_bigfoot": m *= 0.98
	match pid("chassis"):
		"chassis_iron": m *= 0.97
	return 24.0 * speed_mult * m * (0.55 + 0.45 * eff(parts["wheels"])) * (0.9 + 0.1 * eff(parts["chassis"]))


## 弯道安全速度（m/s）：弯越急、轮子越差，安全速度越低
func safe_speed_at(at_s: float) -> float:
	var k := absf(track.heading_at(at_s + 4.0) - track.heading_at(at_s - 4.0)) / 8.0
	if k < 0.004:
		return 999.0
	var grip := 7.5 * (0.6 + 0.4 * eff(parts["wheels"]))
	if pid("wheels") == "wheels_wide":
		grip *= 1.32   # 安全速度约 +15%
	elif pid("wheels") == "wheels_bigfoot":
		grip *= 0.9
	return sqrt(grip / k)


## 前方最近的急弯：返回 [距离, 安全速度]，没有就返回 []
func next_sharp_turn(look: float = 60.0) -> Array:
	var d := 0.0
	while d < look:
		var v := safe_speed_at(s + d)
		if v < top_speed() * 0.9:
			return [d, v]
		d += 2.0
	return []


# =====================================================================
func step(dt: float) -> void:
	if ghost:
		_step_devices(dt)
		_step_drive(dt)
		_step_vertical(dt)
		in_device = [false, false, false, false, false]
		events.clear()
		return
	_step_boiler(dt)
	_step_devices(dt)
	_step_drive(dt)
	_step_vertical(dt)
	_step_obstacles()
	_step_crowd(dt)
	in_device = [false, false, false, false, false]


func _step_boiler(dt: float) -> void:
	# 压力自己往上涨（像烧水壶），锅炉坏了涨得慢
	var regen := Tuning.BOILER_REGEN * eff(parts["boiler"])
	if pid("boiler") == "boiler_high":
		regen *= 1.4
	for i in devices.size():
		if devices[i]["id"] == "coal_feeder" and devices[i]["dur"] > 0 and i < in_held.size() and in_held[i]:
			regen *= 2.5
	pressure += regen * dt
	whistling = in_whistle and pressure > 2.0
	if whistling:
		pressure -= 55.0 * dt
		add_crowd(9.0 * dt)
	pressure = clampf(pressure, 0.0, RED_LINE)
	if pressure >= MAX_PRESSURE:
		over_timer += dt
		var hold := Tuning.EXPLODE_HOLD
		match pid("boiler"):
			"boiler_big": hold = 4.0
			"boiler_high": hold = 1.8
		if over_timer > hold:
			_explode()
	else:
		over_timer = maxf(0.0, over_timer - dt * 2.0)
	stall = maxf(0.0, stall - dt)


func _explode() -> void:
	over_timer = 0.0
	pressure = 20.0
	stall = 1.6
	explosions += 1
	speed *= 0.6
	add_crowd(20.0)
	events.append({"type": "explode"})
	damage("boiler", 1, "爆缸")


func _spend(amount: float) -> bool:
	if pressure < amount:
		events.append({"type": "msg", "text": "蒸汽不够！等压力涨回来"})
		return false
	pressure -= amount
	return true


func _use_device(d: Dictionary) -> void:
	if d["dur"] <= 0:
		events.append({"type": "msg", "text": "%s 已损坏，无法使用" % d["name"]})
		return
	match d["id"]:
		"rocket":
			if not _spend(Tuning.ROCKET_COST):
				return
			boost = Tuning.ROCKET_TIME
			boost_top = Tuning.ROCKET_TOP
			events.append({"type": "rocket"})
			_heat_check(d, 60.0)
		"spring":
			if not grounded:
				return
			if not _spend(Tuning.SPRING_COST):
				return
			grounded = false
			vy = Tuning.SPRING_VY * (1.15 if pid("chassis") == "chassis_alu" else 1.0)
			air_time = 0.0
			air_in_crowd = false
			events.append({"type": "jump"})
			_heat_check(d, 40.0)
		"ram":
			if not _spend(15.0):
				return
			boost = maxf(boost, 1.0)
			boost_top = Tuning.RAM_CHARGE_TOP
			events.append({"type": "charge"})
			_heat_check(d, 50.0)
		"firework":
			if not _spend(10.0):
				return
			firework_t = 2.5
			add_crowd(25.0)
			events.append({"type": "firework"})
			_heat_check(d, 55.0)
		"water_cooler":
			for o in devices:
				o["heat"] = 0.0
			pressure = maxf(0.0, pressure - 25.0)
			events.append({"type": "msg", "text": "喷水降温！"})
			_heat_check(d, 70.0)
		"repair_kit":
			if repairs_left <= 0:
				events.append({"type": "msg", "text": "工具箱用完了"})
				return
			var worst := ""
			var worst_r := 2.0
			for k in parts:
				var r: float = float(parts[k]["dur"]) / parts[k]["max"]
				if r < worst_r:
					worst_r = r
					worst = k
			if worst == "" or worst_r >= 1.0:
				events.append({"type": "msg", "text": "零件都好好的，不用修"})
				return
			repairs_left -= 1
			repair_t = 1.5
			parts[worst]["dur"] += 1
			events.append({"type": "msg", "text": "停车修理：%s +1" % parts[worst]["name"]})


## 装置过热还硬用 → 50% 几率受损
func _heat_check(d: Dictionary, add: float) -> void:
	if d["heat"] > 60.0 and randf() < 0.5:
		damage_device(d, "过热")
	d["heat"] = minf(100.0, d["heat"] + add)


func _step_devices(dt: float) -> void:
	gliding = false
	for i in devices.size():
		var d: Dictionary = devices[i]
		d["heat"] = maxf(0.0, d["heat"] - 18.0 * dt)
		if i < in_device.size() and in_device[i]:
			_use_device(d)
		var held: bool = i < in_held.size() and in_held[i] and d["dur"] > 0
		if not held:
			continue
		match d["id"]:
			"big_rocket":
				if pressure > 2.0:
					pressure -= Tuning.BIG_ROCKET_COST * dt
					boost = maxf(boost, 0.15)
					boost_top = Tuning.BIG_ROCKET_TOP
					d["heat"] = minf(100.0, d["heat"] + 30.0 * dt)
					if d["heat"] >= 99.0:
						damage_device(d, "过热")
						d["heat"] = 60.0
			"glider":
				if grounded:
					if speed > 8.0 and in_device[i]:
						damage_device(d, "在地上张开被刮破")
				else:
					gliding = true
	boost = maxf(0.0, boost - dt)
	firework_t = maxf(0.0, firework_t - dt)
	repair_t = maxf(0.0, repair_t - dt)


func _step_drive(dt: float) -> void:
	var susp := eff(parts["suspension"])
	var top := top_speed()
	var surf := track.surface_at(s)
	if surf == "cobble":
		top *= lerpf(Tuning.COBBLE_SLOW_DAMAGED, Tuning.COBBLE_SLOW_OK, susp)
	if surf == "cobble":
		if pid("wheels") == "wheels_bigfoot" or pid("suspension") == "susp_hydraulic":
			top = top_speed()   # 石板路不减速
		elif pid("wheels") == "wheels_wide":
			top = lerpf(top, top_speed(), 0.25)   # 宽胎在石板路上稳一点
	var power := 0.0 if stall > 0.0 or repair_t > 0.0 else 1.0

	# 自动驾驶速度：平常全速，前方有急弯就提前减速到安全速度
	var target_v := top if auto_drive else 0.0
	if auto_drive:
		var d := 0.0
		while d < 45.0:
			var v_allow := sqrt(pow(safe_speed_at(s + d) * 0.97, 2.0) + 2.0 * 14.0 * d)
			target_v = minf(target_v, v_allow)
			d += 3.0
	var a := 0.0
	if speed < target_v:
		a += (11.0 * (1.0 - maxf(speed, 0.0) / top) + 2.0) * power
	elif speed > target_v + 0.5 and boost <= 0.0:
		a -= 18.0 if auto_drive else 6.0
	if boost > 0.0 and speed < top + boost_top:
		a += 20.0 + (4.0 if boost_top > 12.0 else 0.0)
	if speed > top + (boost_top if boost > 0.0 else 0.0):
		a -= (speed - top) * 0.8
	if grounded:
		a -= G * prev_slope * 0.5
	speed = maxf(0.0, speed + a * dt)
	if repair_t > 0.0:
		speed = move_toward(speed, 0.0, 30.0 * dt)

	# 左右移动：按住就慢慢加速横移，放开就慢慢停下（平滑，不会一下子跳过去）
	var want := in_steer * 6.0 if grounded else lat_vel
	lat_vel = move_toward(lat_vel, want, 16.0 * dt)

	# 弯道太快（通常是在弯道里开火箭）→ 甩尾，被甩向弯道外侧
	var safe := safe_speed_at(s)
	var turn_dir := signf(track.heading_at(s + 4.0) - track.heading_at(s - 4.0))
	skid = maxf(0.0, speed - safe) if grounded else 0.0
	var lat_v := lat_vel
	if skid > 0.0:
		lat_v -= turn_dir * skid * 1.6
		speed -= skid * 1.2 * dt
	s += speed * dt
	lat += lat_v * dt
	s = clampf(s, 0.0, track.length - 0.01)
	psi = atan2(lat_v, maxf(speed, 3.0)) * 0.8 + (turn_dir * minf(skid, 6.0) * 0.06)
	steer_visual = clampf(lat_v / 5.0, -1.0, 1.0)
	wheel_spin += speed * dt / 0.45
	if skid > 1.5 and Engine.get_process_frames() % 20 == 0:
		events.append({"type": "skid"})

	# 被甩到路边 → 撞墙
	wall_cd = maxf(0.0, wall_cd - dt)
	var half := track.width * 0.5 - 0.9
	if absf(lat) > half:
		lat = half * signf(lat)
		lat_vel = 0.0
		if skid > 0.0 and wall_cd <= 0.0:
			wall_cd = 1.0
			speed *= 0.6
			events.append({"type": "wall"})
			damage("wheels", 1, "弯道太快撞墙")

	# 在石板路上开火箭（太快）会磨损轮子
	var cobble_proof := pid("wheels") == "wheels_bigfoot" or pid("suspension") == "susp_hydraulic"
	if surf == "cobble" and grounded and boost > 0.0 and speed > 20.0 and not cobble_proof:
		cobble_wear += dt * (speed - 17.0) / 8.0 * (1.5 - susp)
		if cobble_wear >= 1.0:
			cobble_wear = 0.0
			damage("wheels", 1, "石板路颠簸")


func _step_vertical(dt: float) -> void:
	var h := track.height_at(s)
	var slope := track.slope_at(s)
	if grounded:
		# 路面往下弯得比重力还快（坡顶、跳台边缘）→ 飞起来。与帧率无关。
		var bend := track.slope_at(s + 0.5) - track.slope_at(s - 0.5)
		if speed > 6.0 and -bend * speed * speed > G:
			grounded = false
			vy = speed * track.slope_at(s - 0.4)
			air_time = 0.0
			air_in_crowd = false
		else:
			y = h
			prev_slope = slope
	if not grounded:
		vy -= G * dt * (0.35 if gliding and vy < 0.0 else 1.0)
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
	match pid("suspension"):
		"susp_strong": limit *= 1.3
		"susp_hydraulic": limit *= 2.0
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
		if absf(ds) < 1.5 and dl < 1.4 and y - h < 1.1:
			o["alive"] = false
			if has_working("ram"):
				speed *= 0.92 if boost <= 0.0 else 1.0
				add_crowd(6.0)
				events.append({"type": "smash", "s": o["s"], "lat": o["lat"]})
			else:
				speed *= 0.7 if pid("wheels") == "wheels_bigfoot" else 0.35
				crates_hit += 1
				events.append({"type": "crash", "s": o["s"], "lat": o["lat"]})
				if pid("wheels") == "wheels_bigfoot":
					damage("wheels", 1, "压过木箱")
				else:
					damage("chassis", 1, "撞到木箱")
		elif ds < 0.0 and not o.get("passed", false):
			o["passed"] = true
			if dl < 2.8 and speed > 12.0:
				add_crowd(8.0)
				events.append({"type": "near_miss"})


func _step_crowd(dt: float) -> void:
	if not grounded:
		add_crowd(10.0 * dt)
	crowd = maxf(0.0, crowd - 4.0 * dt)
	tips = minf(Tuning.TIPS_MAX, tips + crowd / 100.0 * 3.5 * dt)
