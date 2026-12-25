extends Node
## 主程序：画面布局（左：我的车 / 中：比赛 / 右：驾驶台）、比赛流程、HUD。
## 流程：选起始装置 → 倒数 → 比赛 → 结算（按 R 重来）

enum State { SELECT, COUNTDOWN, RACE, RESULT, GARAGE }

const LEFT_W := 400
const RIGHT_W := 400
const STARTERS := ["rocket", "spring", "ram"]

var state := State.SELECT
var font: Font
var track: Track
var info: Dictionary
var sim: CarSim
var car: CarVisual
var world_root: Node3D
var camera: Camera3D
var cam_heading := 0.0
var crate_nodes: Array = []
var bc: Broadcast
var was_whistling := false
var placement := 1
var career := {}
var garage: Garage
var career_races := 0      # 测试用：自动连跑几段

var race_time := 0.0
var countdown := 0.0
var tower_time := -1.0
var obj_state := {}            # id → "pending" / "done" / "failed"
var chosen_devices: Array = []
var picking: Array = []

# UI
var viewport: SubViewport
var blueprint: Blueprint
var parts_list: PartsList
var gauge: PressureGauge
var turn_label: Label
var speed_label: Label
var device_cards: Array = []
var profile: ProfileStrip
var timer_label: Label
var objectives_label: RichTextLabel
var crowd_bar: ProgressBar
var tips_label: Label
var toast_box: VBoxContainer
var overlay: PanelContainer
var overlay_label: RichTextLabel

# 测试用（命令行 -- --autopilot / --pick=1 / --shot=路径 / --shot-time=秒）
var style := 0
var showcase := false
var hud: Control
var autopilot := false
var auto_pick: Array = []
var shot_path := ""
var shot_time := -1.0
var shot_garage := ""
var test_loadout: Array = []   # 测试用：开局就装上的零件 id
var sim_accum := 0.0
const SIM_DT := 1.0 / 120.0


func _ready() -> void:
	_parse_args()
	_setup_input()
	font = _make_font()
	_build_ui()
	_enter_select()
	if not auto_pick.is_empty():
		_start(auto_pick.map(func(i): return STARTERS[i]))


# ===================================================================== 输入
func _setup_input() -> void:
	var map := {
				"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"whistle": [KEY_SPACE],
		"dev1": [KEY_J], "dev2": [KEY_K], "dev3": [KEY_L], "dev4": [KEY_U], "dev5": [KEY_I],
		"garage": [KEY_G, KEY_ENTER],
		"restart": [KEY_R], "style": [KEY_F2], "pick1": [KEY_1], "pick2": [KEY_2], "pick3": [KEY_3],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--showcase":
			showcase = true
		elif a.begins_with("--shot-garage="):
			shot_garage = a.split("=")[1]
		elif a.begins_with("--loadout="):
			test_loadout = Array(a.split("=")[1].split(",", false))
		elif a.begins_with("--career="):
			career_races = int(a.split("=")[1])
		elif a.begins_with("--style="):
			style = int(a.split("=")[1])
		elif a == "--autopilot":
			autopilot = true
		elif a.begins_with("--pick="):
			for n in a.split("=")[1].split(","):
				auto_pick.append(int(n) - 1)
		elif a.begins_with("--shot="):
			shot_path = a.split("=")[1]
		elif a.begins_with("--shot-time="):
			shot_time = float(a.split("=")[1])


func _make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC",
		"Noto Sans SC", "Source Han Sans SC", "WenQuanYi Micro Hei", "WenQuanYi Zen Hei", "Hiragino Sans GB", "sans-serif"])
	return f


# ===================================================================== 画面布局
func _panel_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Pal.INK_SOFT
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(16)
	return sb


func _label(text: String, size: int, color: Color = Pal.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _bar(fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 18)
	b.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.15)
	bg.border_color = Pal.INK_SOFT
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 18
	var root := Control.new()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color("2a1f16")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 0)
	root.add_child(hbox)

	# ---------- 左：我的车 ----------
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(LEFT_W, 0)
	left.add_theme_stylebox_override("panel", _panel_style(Pal.PARCHMENT))
	hbox.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)
	lv.add_child(_label("我的车", 30))
	blueprint = Blueprint.new()
	blueprint.font = font
	blueprint.custom_minimum_size = Vector2(0, 300)
	lv.add_child(blueprint)
	parts_list = PartsList.new()
	parts_list.font = font
	parts_list.custom_minimum_size = Vector2(0, 400)
	lv.add_child(parts_list)
	var hint := _label("零件会坏：撞木箱、撞墙、重落地、爆缸、装置过热还硬用。\n绿 = 完好　黄 = 受损（效果打折）　红 = 损坏", 14, Pal.INK_SOFT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(hint)

	# ---------- 中：比赛画面 ----------
	var center := Control.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.clip_contents = true
	hbox.add_child(center)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(svc)
	viewport = SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_2X
	svc.add_child(viewport)
	world_root = Node3D.new()
	viewport.add_child(world_root)
	camera = Camera3D.new()
	camera.fov = 55.0
	camera.far = 600.0
	camera.cull_mask = 1     # 第 2 层是回放用的车，主镜头不看
	viewport.add_child(camera)

	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hud)
	profile = ProfileStrip.new()
	profile.font = font
	profile.anchor_right = 1.0
	profile.offset_left = 16
	profile.offset_top = 16
	profile.offset_right = -16
	profile.offset_bottom = 106
	hud.add_child(profile)

	timer_label = _label("00:00.0", 40, Pal.PARCHMENT)
	timer_label.add_theme_color_override("font_outline_color", Pal.INK)
	timer_label.add_theme_constant_override("outline_size", 8)
	timer_label.anchor_left = 1.0
	timer_label.anchor_right = 1.0
	timer_label.offset_left = -260
	timer_label.offset_right = -24
	timer_label.offset_top = 116
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(timer_label)

	turn_label = _label("", 30, Pal.DANGER)
	turn_label.add_theme_color_override("font_outline_color", Color("1e150e"))
	turn_label.add_theme_constant_override("outline_size", 8)
	turn_label.anchor_left = 0.5
	turn_label.anchor_right = 0.5
	turn_label.offset_left = -300
	turn_label.offset_right = 300
	turn_label.offset_top = 120
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(turn_label)

	var obj_panel := PanelContainer.new()
	obj_panel.add_theme_stylebox_override("panel", _panel_style(Color(Pal.PARCHMENT, 0.92)))
	obj_panel.anchor_top = 1.0
	obj_panel.anchor_bottom = 1.0
	obj_panel.offset_left = 16
	obj_panel.offset_top = -276
	obj_panel.offset_right = 470
	obj_panel.offset_bottom = -76
	hud.add_child(obj_panel)
	objectives_label = RichTextLabel.new()
	objectives_label.bbcode_enabled = true
	objectives_label.fit_content = true
	objectives_label.add_theme_color_override("default_color", Pal.INK)
	objectives_label.add_theme_font_size_override("normal_font_size", 18)
	objectives_label.add_theme_font_size_override("bold_font_size", 18)
	obj_panel.add_child(objectives_label)

	var crowd_panel := PanelContainer.new()
	crowd_panel.add_theme_stylebox_override("panel", _panel_style(Color(Pal.PARCHMENT, 0.92)))
	crowd_panel.anchor_left = 1.0
	crowd_panel.anchor_right = 1.0
	crowd_panel.anchor_top = 1.0
	crowd_panel.anchor_bottom = 1.0
	crowd_panel.offset_left = -330
	crowd_panel.offset_top = -180
	crowd_panel.offset_right = -16
	crowd_panel.offset_bottom = -76
	hud.add_child(crowd_panel)
	var cv := VBoxContainer.new()
	crowd_panel.add_child(cv)
	cv.add_child(_label("观众热度", 18))
	crowd_bar = _bar(Pal.DANGER)
	cv.add_child(crowd_bar)
	tips_label = _label("观众打赏：0 金币", 18, Pal.INK_SOFT)
	cv.add_child(tips_label)

	bc = Broadcast.new()
	add_child(bc)
	bc.setup_ui(hud, font, viewport)

	garage = Garage.new()
	garage.anchor_right = 1.0
	garage.anchor_bottom = 1.0
	garage.offset_left = 20
	garage.offset_top = 20
	garage.offset_right = -20
	garage.offset_bottom = -20
	garage.visible = false
	garage.finished.connect(_on_garage_done)
	hud.add_child(garage)

	toast_box = VBoxContainer.new()
	toast_box.anchor_left = 0.5
	toast_box.anchor_right = 0.5
	toast_box.offset_left = -300
	toast_box.offset_right = 300
	toast_box.offset_top = 180
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toast_box)

	overlay = PanelContainer.new()
	overlay.add_theme_stylebox_override("panel", _panel_style(Color(Pal.PARCHMENT, 0.97)))
	overlay.anchor_left = 0.5
	overlay.anchor_right = 0.5
	overlay.anchor_top = 0.5
	overlay.anchor_bottom = 0.5
	overlay.offset_left = -380
	overlay.offset_right = 380
	overlay.offset_top = -300
	overlay.offset_bottom = 300
	hud.add_child(overlay)
	overlay_label = RichTextLabel.new()
	overlay_label.bbcode_enabled = true
	overlay_label.add_theme_color_override("default_color", Pal.INK)
	overlay_label.add_theme_font_size_override("normal_font_size", 22)
	overlay_label.add_theme_font_size_override("bold_font_size", 22)
	overlay.add_child(overlay_label)

	# ---------- 右：驾驶台 ----------
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(RIGHT_W, 0)
	right.add_theme_stylebox_override("panel", _panel_style(Pal.PARCHMENT))
	hbox.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	rv.add_child(_label("驾驶台", 30))
	gauge = PressureGauge.new()
	gauge.font = font
	gauge.custom_minimum_size = Vector2(0, 290)
	rv.add_child(gauge)
	var boiler_hint := _label("压力会自己涨 → 用装置把它花掉\n满了就按住 空格 拉汽笛放汽（观众爱听）", 15, Pal.INK_SOFT)
	rv.add_child(boiler_hint)
	speed_label = _label("0 km/h", 34)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(speed_label)
	rv.add_child(_label("装置", 16, Pal.INK_SOFT))
	for k in ["J", "K", "L", "U", "I"]:
		var dc := DeviceCard.new()
		dc.key = k
		dc.font = font
		dc.custom_minimum_size = Vector2(0, 76)
		rv.add_child(dc)
		device_cards.append(dc)
	var keys := _label("A D 左右移动（按住）　空格 拉汽笛\nJ K L U I 装置　R 重新开始", 15, Pal.INK_SOFT)
	rv.add_child(keys)


# ===================================================================== 流程
func _enter_select() -> void:
	state = State.SELECT
	picking.clear()
	_build_world([])
	overlay.visible = true
	_show_select_text()
	sim = null
	_refresh_panels()


func _show_select_text() -> void:
	var names := ["小火箭", "弹簧跳板", "铁撞角"]
	var t := "[center][b][font_size=34]%s[/font_size][/b][/center]\n\n" % StageTown.info()["name"]
	t += "所有人开同一辆基础车。选 [b]2 个[/b]起始装置（按数字键）：\n\n"
	var rows := [
		"小火箭　　点按：2 秒加速（耗 30 蒸汽）",
		"弹簧跳板　点按：原地弹起，跳过木箱、在观众区腾空（耗 20）",
		"铁撞角　　被动撞开木箱；点按：冲撞 1 秒（耗 15）",
	]
	for i in 3:
		var mark := "✔ " if picking.has(i) else "　"
		t += "%s[b]按 %d[/b]　%s\n" % [mark, i + 1, rows[i]]
	if not picking.is_empty():
		t += "\n已选：%s" % "、".join(picking.map(func(i): return names[i]))
	t += "\n\n[color=#6b4a2b]操作：车子会自己往前开，过急弯会自己减速；你只要按住 A/D 左右移动。\n"
	t += "锅炉压力会自己往上涨，用装置把蒸汽花掉；满了按住空格拉汽笛放汽，放太慢会爆缸。\n"
	t += "注意：在弯道里开火箭会太快，甩尾撞墙、伤轮子。[/color]"
	overlay_label.text = t


func _pick(i: int) -> void:
	if picking.has(i):
		picking.erase(i)
	else:
		picking.append(i)
	_show_select_text()
	if picking.size() >= 2:
		_start(picking.map(func(k): return STARTERS[k]))


func _start(ids: Array) -> void:
	# 新的一局：每个人都是同样的基础车 + 选的 2 个起始装置
	career = {
		"money": Tuning.START_MONEY, "total": 0.0, "race_no": 1, "inventory": [],
		"loadout": {
			"parts": {"boiler": PartsDB.make("boiler_basic"), "wheels": PartsDB.make("wheels_wood"),
				"suspension": PartsDB.make("susp_basic"), "chassis": PartsDB.make("chassis_wood")},
			"devices": ids.map(func(i): return PartsDB.make(i)),
		},
		"rivals": Broadcast.RIVALS.map(func(r): return {"name": r["name"], "num": r["num"], "money": 50,
			"total": 0.0, "mult": r["mult"], "parts": 0}),
	}
	_start_race()


func _start_race() -> void:
	var lo: Dictionary = career["loadout"]
	if career["race_no"] == 1:
		for id in test_loadout:
			var slot := PartsDB.slot_of(id)
			if slot == "device":
				lo["devices"].append(PartsDB.make(id))
			else:
				lo["parts"][slot] = PartsDB.make(id)
	chosen_devices = lo["devices"].map(func(d): return d["id"])
	info = StageTown.info()
	_build_world(chosen_devices)
	sim = CarSim.new(track, info["start_s"], [])
	sim.load_loadout(lo)
	bc.start(career["rivals"])
	race_time = 0.0
	tower_time = -1.0
	obj_state.clear()
	for o in info["objectives"]:
		obj_state[o["id"]] = "pending"
	for c in toast_box.get_children():
		c.queue_free()
	state = State.COUNTDOWN
	countdown = 3.0
	overlay.visible = false
	cam_heading = track.heading_at(sim.s)
	_refresh_panels()


func _build_world(device_ids: Array, keep_track := false) -> void:
	for c in world_root.get_children():
		world_root.remove_child(c)
		c.queue_free()
	if not keep_track:
		track = StageTown.build_track()
	info = StageTown.info()
	var r := WorldBuilder.build(world_root, track, info)
	crate_nodes = r["crates"]
	for i in track.obstacles.size():
		(crate_nodes[i] as Node3D).visible = track.obstacles[i]["alive"]
	car = CarVisual.new()
	world_root.add_child(car)
	var fixed := {}
	if not career.is_empty():
		for k in career["loadout"]["parts"]:
			fixed[k] = career["loadout"]["parts"][k]["id"]
	car.setup(device_ids, Pal.PLAYER, 2, fixed)
	bc.build(world_root, track, info, r, device_ids)
	Style.apply(style, world_root)
	profile.track = track
	profile.info = info
	var start_s: float = info["start_s"]
	car.position = track.world_pos(start_s, 0.0, track.height_at(start_s))
	car.rotation.y = -track.heading_at(start_s)
	cam_heading = track.heading_at(start_s)
	_update_camera(1.0, start_s, 0.0, track.height_at(start_s))


func _open_garage() -> void:
	state = State.GARAGE
	overlay.visible = false
	garage.auto = autopilot
	garage.open(career)


func _on_garage_done() -> void:
	career["race_no"] += 1
	_start_race()


func _finish() -> void:
	state = State.RESULT
	placement = bc.on_player_finish(race_time, sim)
	for id in ["no_crate", "no_boom"]:
		if obj_state[id] == "pending":
			obj_state[id] = "done"
	for id in obj_state:
		if obj_state[id] == "pending":
			obj_state[id] = "failed"
	var money := 0
	var t := "[center][b][font_size=34]冲过终点！[/font_size][/b][/center]\n"
	t += "[center][font_size=30]第 %d 名 · 本段用时 %s[/font_size][/center]\n\n" % [placement, _fmt_time(race_time)]
	for o in info["objectives"]:
		var ok: bool = obj_state[o["id"]] == "done"
		var r: int = o["reward"] if ok else 0
		money += r
		t += "%s %s%s　+%d\n" % ["✔" if ok else "✘", "【主目标】" if o.get("main", false) else "", o["text"], r]
	var tips := int(sim.tips)
	var place_bonus: int = Tuning.PLACE_BONUS[placement - 1]
	money += tips + place_bonus
	t += "观众打赏　+%d\n" % tips
	t += "完赛名次：第 %d 名　+%d\n" % [placement, place_bonus]
	t += "\n[b][font_size=28]本段收入：%d 金币[/font_size][/b]\n" % money
	# 累计：钱、总时间、零件损坏都带到下一段
	career["money"] += money
	career["total"] += race_time
	career["loadout"]["parts"] = sim.parts.duplicate(true)
	career["loadout"]["devices"] = sim.devices.duplicate(true)
	var order := bc.standings(sim, race_time)
	for k in career["rivals"].size():
		var cr: Dictionary = career["rivals"][k]
		var rs: CarSim = bc.rivals[k]["sim"]
		var fin: float = bc.rivals[k]["finish"]
		if fin < 0.0:
			fin = race_time + maxf(0.0, info["finish_s"] - rs.s) / maxf(rs.speed, 10.0)
		cr["total"] += fin
		var rp := 1
		for i in order.size():
			if order[i]["name"] == cr["name"]:
				rp = i + 1
		cr["money"] += Tuning.PLACE_BONUS[rp - 1] + Tuning.RIVAL_INCOME + randi_range(0, Tuning.RIVAL_INCOME_RANDOM)
	t += "持有金币：%d　　总时间：%s（第 %d 段结束）\n" % [career["money"], _fmt_time(career["total"]), career["race_no"]]
	t += "\n[color=#6b4a2b][b]按 G（或 Enter）进入车库[/b]：竞标稀有零件、逛杂货铺、修车改车。　按 R 重新开始[/color]"
	overlay_label.text = t
	overlay.visible = true
	if autopilot:
		print("PLACE %d" % placement)
		print("CAREER race=%d money=%d total=%.1f rivals=%s" % [career["race_no"], career["money"], career["total"],
			str(career["rivals"].map(func(r): return "%s:%.1fs/%d金/x%.3f" % [r["name"], r["total"], r["money"], r["mult"]]))])
		print("RESULT time=%.2f tower=%.2f money=%d crates_hit=%d explosions=%d tips=%d objectives=%s parts=%s" % [
			race_time, tower_time, money, sim.crates_hit, sim.explosions, tips, str(obj_state), str(sim.parts)])
		if career_races > int(career["race_no"]):
			_open_garage()
		elif shot_path == "":
			get_tree().quit()
		else:
			shot_time = 0.0


# ===================================================================== 每帧
func _process(dt: float) -> void:
	match state:
		State.SELECT:
			for i in 3:
				if Input.is_action_just_pressed("pick%d" % (i + 1)):
					_pick(i)
		State.COUNTDOWN:
			bc.step_sim(dt, false)
			countdown -= dt
			timer_label.text = "%d" % int(ceil(countdown)) if countdown > 0.0 else "出发！"
			if countdown <= 0.0:
				state = State.RACE
				_toast("出发！", Pal.OK)
				timer_label.text = ""
		State.RACE:
			_race_step(dt)
		State.RESULT:
			if Input.is_action_just_pressed("garage"):
				_open_garage()
			if sim:
				sim.auto_drive = false
				sim.in_steer = 0.0
				sim.step(dt)
				bc.step_sim(dt, true)
				race_time += dt   # 继续计时，让后面的对手有完赛时间
	if Input.is_action_just_pressed("style"):
		style = (style + 1) % Style.NAMES.size()
		_toast("画面风格：" + Style.NAMES[style], Pal.BRASS)
		if state == State.SELECT:
			_build_world([])
		else:
			_build_world(chosen_devices, true)   # 保留目前的比赛进度
	if state != State.SELECT and Input.is_action_just_pressed("restart"):
		_enter_select()
	if sim:
		car.sync(sim, track)
		_update_camera(dt, sim.s, sim.lat, sim.y)
		profile.car_s = sim.s
		profile.car_y = sim.y
	profile.queue_redraw()
	bc.update(dt, sim, race_time, state == State.RACE or state == State.RESULT)
	_refresh_panels()
	_check_screenshot()


func _race_step(dt: float) -> void:
	race_time += dt
	if autopilot:
		_autopilot(dt)
	else:
		sim.in_steer = Input.get_axis("left", "right")
		sim.in_whistle = Input.is_action_pressed("whistle")
		for i in 5:
			if Input.is_action_just_pressed("dev%d" % (i + 1)):
				sim.in_device[i] = true
				(device_cards[i] as DeviceCard).flash = 0.15
			sim.in_held[i] = Input.is_action_pressed("dev%d" % (i + 1))
	# 固定步长模拟，结果与帧率无关
	sim_accum += dt
	while sim_accum >= SIM_DT:
		sim.step(SIM_DT)
		bc.step_sim(SIM_DT, true)
		sim_accum -= SIM_DT
	_handle_events()
	bc.record(race_time, car)
	if sim.whistling and not was_whistling:
		bc.on_event({"type": "whistle"}, sim, race_time)
	was_whistling = sim.whistling
	if tower_time < 0.0 and sim.s >= info["tower_s"]:
		tower_time = race_time
		if race_time <= info["tower_deadline"]:
			obj_state["tower"] = "done"
			bc.on_event({"type": "tower"}, sim, race_time)
			_toast("当！钟楼目标完成 +100", Pal.OK)
		else:
			obj_state["tower"] = "failed"
			_toast("钟声已经响过了……", Pal.DANGER)
	if tower_time < 0.0 and race_time > info["tower_deadline"] and obj_state["tower"] == "pending":
		obj_state["tower"] = "failed"
		_toast("钟声已经响过了……", Pal.DANGER)
	if sim.s >= info["finish_s"]:
		_finish()
	timer_label.text = _fmt_time(race_time)


func _handle_events() -> void:
	for e in sim.events:
		bc.on_event(e, sim, race_time)
		match e["type"]:
			"explode":
				car.explode()
				_toast("爆缸！锅炉压力太高", Pal.DANGER)
				if obj_state["no_boom"] == "pending":
					obj_state["no_boom"] = "failed"
			"crash":
				_break_crate(e)
				if obj_state["no_crate"] == "pending":
					obj_state["no_crate"] = "failed"
			"smash":
				_break_crate(e)
			"damage":
				if autopilot:
					print("DMG %.1fs s=%.0f %s %s" % [race_time, sim.s, e["part"], e["reason"]])
				var st := "受损" if e["state"] == "damaged" else ("损坏！" if e["state"] == "broken" else "")
				_toast("%s %s（%s）" % [e["part"], st, e["reason"]], Pal.WARN if e["state"] == "damaged" else Pal.DANGER)
			"hard_landing":
				_toast("重落地！", Pal.DANGER)
			"objective":
				obj_state[e["id"]] = "done"
				_toast("目标完成：在观众区腾空 +20", Pal.OK)
			"msg":
				_toast(e["text"], Pal.INK_SOFT)
	sim.events.clear()


func _break_crate(e: Dictionary) -> void:
	for i in track.obstacles.size():
		var o: Dictionary = track.obstacles[i]
		if o["s"] == e["s"] and o["lat"] == e["lat"]:
			var n: Node3D = crate_nodes[i]
			var p := CPUParticles3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.35, 0.35, 0.35)
			bm.material = Pal.mat(Color("9a6b3c"))
			p.mesh = bm
			p.one_shot = true
			p.explosiveness = 1.0
			p.amount = 16
			p.lifetime = 1.2
			p.spread = 180.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 8.0
			p.position = n.position + Vector3(0, 0.7, 0)
			world_root.add_child(p)
			p.emitting = true
			n.visible = false


func _update_camera(dt: float, s: float, lat: float, y: float) -> void:
	var target_h := track.heading_at(s) + (sim.psi if sim else 0.0)
	cam_heading = lerp_angle(cam_heading, target_h, clampf(dt * 4.0, 0.0, 1.0))
	var fwd := Vector3(sin(cam_heading), 0, -cos(cam_heading))
	var car_pos := track.world_pos(s, lat, y)
	var ground_y := track.height_at(s)
	var target := Vector3(car_pos.x, ground_y, car_pos.z)
	if showcase:
		# 展示用镜头：靠近、低角度、斜后方
		var right := Vector3(cos(cam_heading), 0, sin(cam_heading))
		camera.position = target - fwd * 6.5 + right * 3.5 + Vector3(0, 3.2, 0)
		camera.look_at(target + fwd * 7.0 + Vector3(0, 1.2, 0), Vector3.UP)
		hud.visible = false
		return
	camera.position = target - fwd * 14.0 + Vector3(0, 13.5, 0)
	camera.look_at(target + fwd * 9.0, Vector3.UP)


func _refresh_panels() -> void:
	blueprint.sim = sim
	parts_list.sim = sim
	blueprint.queue_redraw()
	parts_list.queue_redraw()
	for i in 5:
		var dc: DeviceCard = device_cards[i]
		dc.device = sim.devices[i] if sim and i < sim.devices.size() else {}
		dc.locked = sim != null and i >= sim.device_slots()
		dc.flash = maxf(0.0, dc.flash - get_process_delta_time())
		dc.queue_redraw()
	if sim:
		gauge.pressure = sim.pressure
		gauge.over = sim.over_timer
		var turn := sim.next_sharp_turn(50.0)
		if sim.skid > 0.5:
			turn_label.text = "甩尾！弯道里太快了！"
		elif not turn.is_empty() and sim.boost > 0.0:
			turn_label.text = "小心！火箭冲进弯道会甩尾"
		else:
			turn_label.text = ""
		speed_label.text = "%d km/h" % int(sim.speed_kmh())
		crowd_bar.value = sim.crowd
		tips_label.text = "观众打赏：%d 金币" % int(sim.tips)
		var t := "[b]本段目标[/b]\n"
		for o in info["objectives"]:
			var st: String = obj_state.get(o["id"], "pending")
			var mark := "☐"
			var col := "#3b2a1a"
			if st == "done":
				mark = "✔"
				col = "#4f8a3c"
			elif st == "failed":
				mark = "✘"
				col = "#b8342a"
			t += "[color=%s]%s %s%s　+%d[/color]\n" % [col, mark, "★ " if o.get("main", false) else "", o["text"], o["reward"]]
		objectives_label.text = t
	gauge.queue_redraw()


func _toast(text: String, color: Color) -> void:
	var l := _label(text, 30, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color("1e150e"))
	l.add_theme_constant_override("outline_size", 8)
	toast_box.add_child(l)
	while toast_box.get_child_count() > 4:
		toast_box.get_child(0).free()
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _fmt_time(t: float) -> String:
	return "%02d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]


# ===================================================================== 测试工具
## 简单的自动驾驶：左右移到最不会撞箱的位置，压力高就用装置或拉汽笛。
func _autopilot(_dt: float) -> void:
	var best := sim.lat
	var best_cost := INF
	for cand in [-5.0, -3.5, -1.75, 0.0, 1.75, 3.5, 5.0]:
		var cost := absf(cand - sim.lat) * 0.6
		for o in track.obstacles:
			if not o["alive"]:
				continue
			var ds: float = o["s"] - sim.s
			if ds > -1.0 and ds < 35.0 and absf(o["lat"] - cand) < 1.8:
				cost += 40.0 - ds
		if cost < best_cost:
			best_cost = cost
			best = cand
	sim.in_steer = clampf((best - sim.lat) * 0.8 - sim.lat_vel * 0.25, -1.0, 1.0)
	var slow: bool = not sim.next_sharp_turn(70.0).is_empty()
	# 石板路上开火箭会颠坏轮子（除非有大脚轮 / 液压悬挂），自动驾驶避开
	if track.surface_at(sim.s) == "cobble" or track.surface_at(sim.s + 30.0) == "cobble":
		if not (sim.pid("wheels") == "wheels_bigfoot" or sim.pid("suspension") == "susp_hydraulic"):
			slow = true
	sim.in_whistle = sim.pressure > 95.0
	for i in sim.devices.size():
		var d: Dictionary = sim.devices[i]
		if d["heat"] > 10.0 and not d["id"] in ["big_rocket", "glider", "coal_feeder"]:
			continue
		match d["id"]:
			"spring":
				if track.in_crowd_zone(sim.s) and sim.grounded and not sim.crowd_air_done:
					sim.in_device[i] = true
			"rocket":
				if sim.pressure > 70.0 and not slow:
					sim.in_device[i] = true
			"big_rocket":
				sim.in_held[i] = sim.pressure > 35.0 and not slow and d["heat"] < 80.0
			"glider":
				sim.in_held[i] = not sim.grounded and sim.vy < 0.0
			"firework":
				if track.in_crowd_zone(sim.s) and sim.pressure > 40.0:
					sim.in_device[i] = true
			"coal_feeder":
				sim.in_held[i] = sim.pressure < 50.0
			"water_cooler":
				if sim.pressure > 90.0:
					sim.in_device[i] = true
			"repair_kit":
				if sim.any_damaged() and slow:
					sim.in_device[i] = true
	for i in sim.devices.size():
		if sim.devices[i]["id"] in ["big_rocket", "glider", "coal_feeder"]:
			pass
		elif sim.devices[i]["heat"] > 10.0:
			sim.in_held[i] = false


func _check_screenshot() -> void:
	if shot_path == "":
		return
	var ready := false
	if shot_garage != "":
		ready = state == State.GARAGE and garage.phase == shot_garage and garage.ai_wait <= 0.45
	elif shot_time < 0.0:
		ready = state == State.SELECT and Engine.get_process_frames() > 30
	elif state == State.RESULT:
		ready = true
	elif state == State.RACE and race_time >= shot_time:
		ready = true
	if not ready:
		return
	var path := shot_path
	shot_path = ""
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT saved ", path)
	get_tree().quit()
