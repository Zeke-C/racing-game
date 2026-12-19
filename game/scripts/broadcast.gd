class_name Broadcast
extends Node
## 赛事转播：对手车、名次板、解说员、望远镜子画面、新闻片回放、观众反应。
## main.gd 负责呼叫；这里管所有“像在看转播”的东西。

const PLAYER_NAME := "红隼"
const PLAYER_NUM := 2
const RIVALS := [
	{"name": "铁锈公爵", "num": 1, "color": "3a6b4a", "mult": 0.97, "s_off": 10.0, "lat": -2.5},
	{"name": "黄铜寡妇", "num": 3, "color": "2f4f6f", "mult": 0.94, "s_off": 5.0, "lat": 2.5},
	{"name": "老锅炉", "num": 4, "color": "6b5a4a", "mult": 0.88, "s_off": -5.0, "lat": -2.5},
]

const LINES := {
	"start": ["各位观众！大拉力赛第 1 段·城镇出发日，比赛开始！", "汽笛一响，四台蒸汽车冲出起点！"],
	"land": ["%s飞起来了！腾空 %.1f 秒！", "漂亮的飞跃！看台上一片欢呼！", "%s在空中待了 %.1f 秒——观众都站起来了！"],
	"near_miss": ["惊险！%s擦着木箱闪过去了！", "差一点点！观众倒吸一口气！"],
	"crash": ["哎呀！%s一头撞上木箱！", "木箱碎了一地——车子也不好受！"],
	"smash": ["撞角开路！木箱应声粉碎！", "%s直接撞穿木箱，毫不减速！"],
	"explode": ["砰！%s的锅炉爆缸了！", "锅炉压力太高——爆了！观众又惊又喜！"],
	"rocket": ["火箭点火！%s像炮弹一样冲出去！", "%s开火箭了！"],
	"whistle": ["汽笛长鸣！看台跟着一起欢呼！", "%s拉响汽笛，观众热情高涨！"],
	"skid": ["太快了！%s在弯道里甩尾！", "轮胎尖叫！%s差点冲出去！"],
	"wall": ["%s撞上墙了！", "砰！擦墙而过，轮子吃了一记！"],
	"damage": ["%s的%s冒烟了！得小心点！", "零件出状况了——%s的%s不太妙！"],
	"pass": ["%s超过了%s！现在第 %d！", "精彩超车！%s把%s甩在后面，升到第 %d！"],
	"passed": ["%s被%s超车了！掉到第 %d！", "%s慢了一步，被%s追过去——现在第 %d！"],
	"tower": ["当——钟声响起！%s准时通过钟楼！"],
	"finish": ["%s冲过终点！第 %d 名！"],
	"rival_boost": ["%s加速了！后面的人要小心！", "%s的锅炉全开！"],
}

var font: Font
var track: Track
var info: Dictionary
var world_root: Node3D
var crowd: Crowd
var rivals: Array = []          # [{def, sim, car, finish, weave_t, target}]
var player_finish := -1.0
var last_place := 0
var pass_cd := 0.0
var boost_cd := 0.0

# UI
var board: StandingsBoard
var commentator: Commentator
var telescope: Telescope
var stamp: Label
var tel_target := 0
var tel_switch := 0.0

# 回放
var replay_car: CarVisual
var rec: Array = []             # [[时间, Transform3D]]
var replay_pending := -1.0      # 事件发生的时间
var replay_pos := 0.0
var replaying := false
var replay_end := -1.0
var replay_cd := 0.0
var replay_caption := ""


func setup_ui(hud: Control, f: Font, main_viewport: Viewport) -> void:
	font = f
	stamp = Label.new()
	stamp.text = "● 实况转播"
	stamp.add_theme_font_size_override("font_size", 24)
	stamp.add_theme_color_override("font_color", Color("a8322a"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Pal.PARCHMENT, 0.75)
	sb.border_color = Color("a8322a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	stamp.add_theme_stylebox_override("normal", sb)
	stamp.position = Vector2(26, 124)
	stamp.rotation = -0.08
	hud.add_child(stamp)

	board = StandingsBoard.new()
	board.font = font
	board.anchor_left = 1.0
	board.anchor_right = 1.0
	board.offset_left = -330
	board.offset_right = -16
	board.offset_top = 172
	board.offset_bottom = 172 + 48 + 4 * 30
	hud.add_child(board)

	telescope = Telescope.new()
	telescope.font = font
	telescope.anchor_left = 1.0
	telescope.anchor_right = 1.0
	telescope.offset_left = -270
	telescope.offset_right = -16
	telescope.offset_top = 366
	telescope.offset_bottom = 366 + 280
	hud.add_child(telescope)
	telescope.setup(main_viewport, 230)

	commentator = Commentator.new()
	commentator.font = font
	commentator.anchor_top = 1.0
	commentator.anchor_bottom = 1.0
	commentator.anchor_right = 1.0
	commentator.offset_left = 16
	commentator.offset_right = -16
	commentator.offset_top = -62
	commentator.offset_bottom = -12
	hud.add_child(commentator)


## 每次重建场景时呼叫：对手车外观、回放用的车
func build(root: Node3D, t: Track, i: Dictionary, r: Dictionary, device_ids: Array) -> void:
	world_root = root
	track = t
	info = i
	crowd = r["crowd"]
	for rv in rivals:
		rv["car"] = null
	for k in RIVALS.size():
		var d: Dictionary = RIVALS[k]
		var c := CarVisual.new()
		root.add_child(c)
		c.setup([], Color(d["color"]), d["num"])
		var s: float = info["start_s"] + d["s_off"]
		c.position = track.world_pos(s, d["lat"], track.height_at(s))
		c.rotation.y = -track.heading_at(s)
		if k < rivals.size():
			rivals[k]["car"] = c
		else:
			rivals.append({"def": d, "sim": null, "car": c, "finish": -1.0, "weave_t": 0.0, "target": d["lat"]})
	replay_car = CarVisual.new()
	root.add_child(replay_car)
	replay_car.setup(device_ids)
	replay_car.set_layer(2)
	replay_car.visible = false


## 开赛：建立对手的模拟
func start(career_rivals: Array = []) -> void:
	player_finish = -1.0
	last_place = 0
	rec.clear()
	replay_pending = -1.0
	replaying = false
	replay_cd = 0.0
	telescope.set_replay(false)
	for k in rivals.size():
		var rv: Dictionary = rivals[k]
		var d: Dictionary = rv["def"]
		var s := CarSim.new(track, info["start_s"] + d["s_off"], [])
		s.ghost = true
		s.speed_mult = career_rivals[k]["mult"] if k < career_rivals.size() else d["mult"]
		s.lat = d["lat"]
		rv["sim"] = s
		rv["finish"] = -1.0
		rv["target"] = d["lat"]
		rv["weave_t"] = randf_range(1.0, 3.0)
	commentator.queue.clear()
	commentator.say(_pick("start"), 3)


func step_sim(dt: float, racing: bool) -> void:
	for rv in rivals:
		var s: CarSim = rv["sim"]
		if s == null:
			continue
		s.auto_drive = racing and rv["finish"] < 0.0
		s.step(dt)


## 每帧：对手 AI、外观、名次板、望远镜、回放、观众
func update(dt: float, player: CarSim, race_time: float, racing: bool) -> void:
	if player == null:
		crowd.update(dt, info["start_s"], 0.0)
		return
	pass_cd = maxf(0.0, pass_cd - dt)
	boost_cd = maxf(0.0, boost_cd - dt)
	replay_cd = maxf(0.0, replay_cd - dt)
	# 对手 AI：慢慢在车道间晃，偶尔加速
	for rv in rivals:
		var s: CarSim = rv["sim"]
		rv["weave_t"] -= dt
		if rv["weave_t"] <= 0.0:
			rv["target"] = randf_range(-4.0, 4.0)
			rv["weave_t"] = randf_range(2.0, 5.0)
		s.in_steer = clampf((rv["target"] - s.lat) * 0.5 - s.lat_vel * 0.2, -1.0, 1.0)
		if racing and boost_cd <= 0.0 and s.boost <= 0.0 and randf() < dt * 0.04 and s.next_sharp_turn(70.0).is_empty():
			s.boost = 1.6
			boost_cd = 4.0
			if absf(s.s - player.s) < 80.0:
				commentator.say(_pick("rival_boost") % rv["def"]["name"], 1)
		if rv["finish"] < 0.0 and s.s >= info["finish_s"] and racing:
			rv["finish"] = race_time
		(rv["car"] as CarVisual).sync(s, track)
	# 名次
	var order := standings(player, race_time)
	var rows: Array = []
	var leader: Dictionary = order[0]
	for e in order:
		var gap := "--"
		if e != leader:
			if e["finish"] >= 0.0 and leader["finish"] >= 0.0:
				gap = "+%.1fs" % (e["finish"] - leader["finish"])
			else:
				var ref_s: float = leader["s"]
				gap = "+%.1fs" % (maxf(0.0, ref_s - e["s"]) / maxf(e["speed"], 8.0))
		rows.append({"num": e["num"], "name": e["name"] + (" · 你" if e["me"] else ""), "gap": gap, "color": e["color"], "me": e["me"]})
	board.set_rows(rows)
	var place := my_place(player, race_time)
	if racing and race_time > 3.0 and last_place != 0 and place != last_place and pass_cd <= 0.0:
		pass_cd = 2.0
		if place < last_place:
			var who: Dictionary = order[place]       # 刚被你超过、现在在你后面的人
			commentator.say(_pick("pass") % [PLAYER_NAME, who["name"], place], 2)
		else:
			var who2: Dictionary = order[place - 2]  # 刚超过你、现在在你前面的人
			commentator.say(_pick("passed") % [PLAYER_NAME, who2["name"], place], 2)
	last_place = place
	# 空档时解说员聊两句
	if racing and commentator.idle_time() > 4.0:
		if randf() < 0.5:
			var gl: String = rows[0]["name"]
			commentator.say("目前领先的是%s，%s排第 %d。" % [gl, PLAYER_NAME, place], 0)
		else:
			commentator.say("观众热度 %d%%！看台%s" % [int(player.crowd), "快坐不住了！" if player.crowd > 50.0 else "还在等精彩的动作！"], 0)
	# 观众
	crowd.update(dt, player.s, player.crowd / 100.0)
	# 回放 / 望远镜
	_update_replay(dt, race_time)
	if not replaying:
		_update_telescope(dt, player)


func standings(player: CarSim, race_time: float) -> Array:
	var list: Array = [{"name": PLAYER_NAME, "num": PLAYER_NUM, "color": Pal.PLAYER, "s": player.s,
		"speed": player.speed, "finish": player_finish, "me": true}]
	for rv in rivals:
		var s: CarSim = rv["sim"]
		list.append({"name": rv["def"]["name"], "num": rv["def"]["num"], "color": Color(rv["def"]["color"]),
			"s": s.s, "speed": s.speed, "finish": rv["finish"], "me": false})
	list.sort_custom(func(a, b):
		if a["finish"] >= 0.0 and b["finish"] >= 0.0:
			return a["finish"] < b["finish"]
		if a["finish"] >= 0.0:
			return true
		if b["finish"] >= 0.0:
			return false
		return a["s"] > b["s"])
	return list


func my_place(player: CarSim, race_time: float) -> int:
	var order := standings(player, race_time)
	for i in order.size():
		if order[i]["me"]:
			return i + 1
	return 1


func on_player_finish(race_time: float, player: CarSim) -> int:
	player_finish = race_time
	var p := my_place(player, race_time)
	commentator.say(_pick("finish") % [PLAYER_NAME, p], 3)
	return p


## 玩家的事件 → 解说、观众反应、回放
func on_event(e: Dictionary, player: CarSim, race_time: float) -> void:
	var n := PLAYER_NAME
	match e["type"]:
		"land":
			if e["air"] > 0.5:
				var l := _pick("land")
				commentator.say(l % [n, e["air"]] if l.count("%") == 2 else l, 2)
				crowd.burst(player.s, 1.0)
			if e["air"] > 0.7:
				_queue_replay(race_time - 0.2, "精彩回放 · 飞跃 %.1f 秒" % e["air"])
		"near_miss":
			commentator.say(_fmt1(_pick("near_miss"), n), 1)
			crowd.burst(player.s, 0.6)
		"crash":
			commentator.say(_fmt1(_pick("crash"), n), 2)
			crowd.burst(player.s, 0.8)
			_queue_replay(race_time, "精彩回放 · 撞箱")
		"smash":
			commentator.say(_fmt1(_pick("smash"), n), 1)
			crowd.burst(player.s, 0.6)
		"explode":
			commentator.say(_fmt1(_pick("explode"), n), 3)
			crowd.burst(player.s, 1.0)
			_queue_replay(race_time, "精彩回放 · 爆缸！")
		"rocket":
			commentator.say(_fmt1(_pick("rocket"), n), 1)
		"skid":
			commentator.say(_fmt1(_pick("skid"), n), 2)
		"wall":
			commentator.say(_fmt1(_pick("wall"), n), 2)
		"damage":
			var l2 := _pick("damage")
			commentator.say(l2 % [n, e["part"]], 1)
		"whistle":
			commentator.say(_fmt1(_pick("whistle"), n), 1)
			crowd.burst(player.s, 0.4)
		"tower":
			commentator.say(_pick("tower") % n, 3)
			crowd.burst(player.s, 0.8)


func record(race_time: float, car: CarVisual) -> void:
	rec.append([race_time, car.global_transform])
	while not rec.is_empty() and rec[0][0] < race_time - 6.0:
		rec.pop_front()


func _queue_replay(at: float, caption: String) -> void:
	if replay_cd > 0.0 or replaying or replay_pending >= 0.0 or at < 2.5:
		return
	replay_pending = at
	replay_caption = caption


func _update_replay(dt: float, race_time: float) -> void:
	if replay_pending >= 0.0 and race_time >= replay_pending + 1.0:
		replay_pos = replay_pending - 2.0
		replay_end = replay_pending + 1.0
		replay_pending = -1.0
		replaying = true
		replay_car.visible = true
		telescope.set_replay(true)
		telescope.label = replay_caption
	if not replaying:
		return
	replay_pos += dt * 0.8   # 稍微慢动作
	var xf := _sample(replay_pos)
	replay_car.global_transform = xf
	var o := xf.origin
	var f := -xf.basis.z.normalized()
	var r := xf.basis.x.normalized()
	telescope.look(o + r * 6.5 + Vector3(0, 2.4, 0) + f * 3.0, o + Vector3(0, 0.8, 0))
	if replay_pos >= replay_end:
		replaying = false
		replay_cd = 4.0
		replay_car.visible = false
		telescope.set_replay(false)


func _sample(t: float) -> Transform3D:
	if rec.is_empty():
		return Transform3D()
	for i in range(1, rec.size()):
		if rec[i][0] >= t:
			var a: Array = rec[i - 1]
			var b: Array = rec[i]
			var k := clampf((t - a[0]) / maxf(b[0] - a[0], 0.0001), 0.0, 1.0)
			return (a[1] as Transform3D).interpolate_with(b[1], k)
	return rec[-1][1]


func _update_telescope(dt: float, player: CarSim) -> void:
	tel_switch -= dt
	if tel_switch <= 0.0:
		# 优先看紧跟在你前后的人
		var best := 0
		var best_d := INF
		for k in rivals.size():
			var d := absf((rivals[k]["sim"] as CarSim).s - player.s)
			if d < best_d and d > 3.0:
				best_d = d
				best = k
		tel_target = best
		tel_switch = 6.0
	var rv: Dictionary = rivals[tel_target]
	var c: CarVisual = rv["car"]
	var o := c.global_position
	var f := -c.global_transform.basis.z.normalized()
	var r := c.global_transform.basis.x.normalized()
	telescope.look(o - f * 7.5 + r * 2.5 + Vector3(0, 3.2, 0), o + f * 3.0 + Vector3(0, 0.8, 0))
	telescope.label = "望远镜 · %d 号 %s" % [rv["def"]["num"], rv["def"]["name"]]


func _pick(key: String) -> String:
	var arr: Array = LINES[key]
	return arr[randi() % arr.size()]


func _fmt1(l: String, n: String) -> String:
	return l % n if l.count("%s") == 1 else l
