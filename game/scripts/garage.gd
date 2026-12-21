class_name Garage
extends PanelContainer
## 车库：① 稀有零件竞标（竞标“挑选顺位”，For Sale 式）→ ② 特别设施（杂货铺）→ ③ 修理与装配
## career 字典由 main.gd 保管，这里直接修改。完成后发出 finished 信号。

signal finished

var career: Dictionary
var auto := false               # 测试用：自动帮玩家做决定
var phase := ""
var body: VBoxContainer
var title: Label
var money_label: Label
var content: VBoxContainer
var footer: HBoxContainer

# 竞标
var cards: Array = []           # 场上的零件 id
var bidders: Array = []         # [{name, me, money, values}]
var bids := {}                  # 名字 → 目前出价
var active: Array = []          # 还在场上的名字
var high := 0
var turn := 0
var pass_order: Array = []
var log_lines: Array = []
var ai_wait := 0.0
var pick_order: Array = []
var pick_index := 0
var auto_wait := 0.0


func _init() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Pal.PARCHMENT, 0.98)
	sb.border_color = Pal.INK_SOFT
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(22)
	add_theme_stylebox_override("panel", sb)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	add_child(body)
	var top := HBoxContainer.new()
	body.add_child(top)
	title = _label("", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	money_label = _label("", 26, Pal.INK_SOFT)
	top.add_child(money_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	footer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	body.add_child(footer)


func open(c: Dictionary) -> void:
	career = c
	visible = true
	_start_auction()


# ===================================================================== 小工具
func _label(text: String, size: int, color: Color = Pal.INK, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, cb: Callable, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.add_theme_font_size_override("font_size", 19)
	b.custom_minimum_size = Vector2(0, 40)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color("c9a24a"), "hover": Color("dbb75e"), "pressed": Color("a8843a"),
			"disabled": Color("cfc3a5"), "focus": Color("c9a24a")}[st]
		sb.border_color = Pal.INK_SOFT
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Pal.INK)
	b.add_theme_color_override("font_hover_color", Pal.INK)
	b.add_theme_color_override("font_pressed_color", Pal.INK)
	b.add_theme_color_override("font_disabled_color", Color(Pal.INK, 0.4))
	b.pressed.connect(cb)
	return b


func _clear(box: Container) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


func _pips(p: Dictionary) -> String:
	return "●".repeat(p["dur"]) + "○".repeat(p["max"] - p["dur"])


func _card(id: String, extra: Control = null) -> PanelContainer:
	var info: Dictionary = PartsDB.info(id)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.PARCHMENT_DARK
	sb.border_color = Pal.BRASS if info["rarity"] == "rare" else Pal.INK_SOFT
	sb.set_border_width_all(4 if info["rarity"] == "rare" else 2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(240, 0)
	var v := VBoxContainer.new()
	pc.add_child(v)
	var slot: String = PartsDB.SLOT_NAMES[info["slot"]]
	if info["slot"] == "device":
		slot += " · " + info["op"]
	v.add_child(_label(slot + ("　★稀有" if info["rarity"] == "rare" else ""), 15, Pal.INK_SOFT))
	v.add_child(_label(info["name"], 24))
	var d := _label(info["desc"], 16, Pal.INK_SOFT, true)
	d.custom_minimum_size = Vector2(210, 0)
	v.add_child(d)
	v.add_child(_label("耐久 %d 格" % info["dur"], 15, Pal.INK_SOFT))
	if extra:
		v.add_child(extra)
	return pc


func _refresh_money() -> void:
	money_label.text = "金币：%d" % career["money"]


# ===================================================================== ① 竞标
func _start_auction() -> void:
	phase = "auction"
	title.text = "车库 ① 稀有零件竞标"
	var pool: Array = PartsDB.RARE_POOL.duplicate()
	pool.shuffle()
	cards = pool.slice(0, 4)
	bidders = [{"name": "红隼（你）", "me": true, "money": career["money"], "total": career["total"], "values": {}}]
	for r in career["rivals"]:
		var vals := {}
		for c in cards:
			vals[c] = randi_range(Tuning.AI_VALUE_MIN, Tuning.AI_VALUE_MAX)
		bidders.append({"name": r["name"], "me": false, "money": r["money"], "total": r["total"], "values": vals, "ref": r})
	bidders.sort_custom(func(a, b): return a["total"] > b["total"])   # 总时间最慢的先开始
	bids.clear()
	active.clear()
	for b in bidders:
		bids[b["name"]] = 0
		active.append(b["name"])
	high = 0
	turn = 0
	pass_order.clear()
	log_lines = ["竞标开始！总时间最慢的 %s 先出价。" % bidders[0]["name"]]
	ai_wait = 0.8
	_draw_auction()


func _bidder(name: String) -> Dictionary:
	for b in bidders:
		if b["name"] == name:
			return b
	return {}


func _current() -> Dictionary:
	return _bidder(active[turn % active.size()])


func _draw_auction() -> void:
	_refresh_money()
	_clear(content)
	_clear(footer)
	content.add_child(_label("竞标的不是哪一个零件，而是【挑选顺位】：出价最高的人先挑。\n退出时付自己出价的一半（还没出价就免费）；最后留下的人付全额。", 17, Pal.INK_SOFT, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	for c in cards:
		row.add_child(_card(c))
	# 出价情况
	var status := "目前最高价：%d 金币\n" % high
	for b in bidders:
		var n: String = b["name"]
		var st := "出价 %d" % bids[n] if n in active else "已退出（第 %d 个退出）" % (pass_order.find(n) + 1)
		status += "%s　%s　%s\n" % ["▶" if n in active and _current()["name"] == n else "　", n, st]
	content.add_child(_label(status, 19))
	content.add_child(_label("\n".join(log_lines.slice(maxi(0, log_lines.size() - 5))), 16, Pal.INK_SOFT))
	if _current().get("me", false):
		var me := _current()
		var b10 := high + 10
		var b30 := high + 30
		footer.add_child(_label("轮到你了！", 22, Pal.DANGER))
		footer.add_child(_button("出价 %d" % b10, func(): _raise(b10), b10 <= me["money"]))
		footer.add_child(_button("出价 %d" % b30, func(): _raise(b30), b30 <= me["money"]))
		footer.add_child(_button("退出（付 %d）" % ceili(bids[me["name"]] / 2.0), _pass_turn))


func _raise(amount: int) -> void:
	var who := _current()
	high = amount
	bids[who["name"]] = amount
	log_lines.append("%s 出价 %d。" % [who["name"], amount])
	turn += 1
	ai_wait = 0.7
	_after_turn()


func _pass_turn() -> void:
	var who := _current()
	var idx := turn % active.size()
	active.erase(who["name"])
	pass_order.append(who["name"])
	log_lines.append("%s 退出，付 %d。" % [who["name"], ceili(bids[who["name"]] / 2.0)])
	if active.size() > 0:
		turn = idx % active.size()
	ai_wait = 0.7
	_after_turn()


func _after_turn() -> void:
	if active.size() == 1:
		var w: String = active[0]
		pass_order.append(w)
		log_lines.append("%s 以 %d 金币得到第一顺位！" % [w, high])
		_settle_payments()
		_start_picking()
		return
	_draw_auction()


func _settle_payments() -> void:
	var winner: String = pass_order[-1]
	for b in bidders:
		var n: String = b["name"]
		var pay: int = bids[n] if n == winner else ceili(bids[n] / 2.0)
		if b["me"]:
			career["money"] -= pay
		else:
			b["ref"]["money"] -= pay


func _ai_decide(b: Dictionary) -> void:
	var vals: Array = b["values"].values()
	vals.sort()
	var best: int = vals[-1]
	var second: int = vals[-2] if vals.size() > 1 else 0
	# 越想要某一个零件（跟第二想要的差距越大），越愿意为了第一顺位出高价
	var want := int(best * 0.6 + (best - second) * 0.8 + randf_range(-10, 10))
	# 钱越多越敢出价（不然钱只会一直堆着）
	want = int(want * clampf(float(b["money"]) / Tuning.AI_RICH_MONEY, 0.6, 2.5))
	want = mini(want, b["money"])
	if high + 10 <= want:
		_raise(high + (10 if randf() < 0.7 else 20))
	else:
		_pass_turn()


# ---------- 挑选 ----------
func _start_picking() -> void:
	phase = "pick"
	pick_order = pass_order.duplicate()
	pick_order.reverse()
	pick_index = 0
	ai_wait = 0.8
	_draw_pick()


func _draw_pick() -> void:
	_refresh_money()
	title.text = "车库 ① 依顺位挑零件"
	_clear(content)
	_clear(footer)
	var order_txt := "挑选顺位："
	for i in pick_order.size():
		order_txt += "%s%d. %s　" % ["▶" if i == pick_index else "", i + 1, pick_order[i]]
	content.add_child(_label(order_txt, 19))
	content.add_child(_label("\n".join(log_lines.slice(maxi(0, log_lines.size() - 4))), 16, Pal.INK_SOFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	var my_turn: bool = pick_index < pick_order.size() and _bidder(pick_order[pick_index]).get("me", false)
	for c in cards:
		var btn: Control = null
		if my_turn:
			btn = _button("就选这个", func(): _take(c))
		row.add_child(_card(c, btn))
	if my_turn:
		footer.add_child(_label("轮到你挑了！", 22, Pal.DANGER))


func _take(id: String) -> void:
	var who := _bidder(pick_order[pick_index])
	cards.erase(id)
	log_lines.append("%s 拿走了【%s】。" % [who["name"], PartsDB.info(id)["name"]])
	if who["me"]:
		career["inventory"].append(PartsDB.make(id))
	else:
		who["ref"]["parts"] += 1
		who["ref"]["mult"] += Tuning.RIVAL_PART_SPEEDUP   # 对手拿到稀有零件：车子变快一点
	pick_index += 1
	ai_wait = 0.8
	if pick_index >= pick_order.size() or cards.is_empty():
		_start_facility()
	else:
		_draw_pick()


func _ai_pick(b: Dictionary) -> void:
	var best: String = cards[0]
	for c in cards:
		if b["values"][c] > b["values"][best]:
			best = c
	_take(best)


# ===================================================================== ② 特别设施
func _start_facility() -> void:
	if int(career["race_no"]) % 2 == 1:
		_draw_shop()
	else:
		phase = "facility"
		title.text = "车库 ② 特别设施"
		_refresh_money()
		_clear(content)
		_clear(footer)
		content.add_child(_label("这一段之后的特别设施是【赞助商合约 / 发明家工作坊】，还在制作中。\n杂货铺每两段出现一次，下一段之后会再开门。", 20, Pal.INK, true))
		footer.add_child(_button("下一步：修理与装配", _draw_assembly))


func _draw_shop() -> void:
	phase = "shop"
	title.text = "车库 ② 杂货铺（每两段开一次）"
	_refresh_money()
	_clear(content)
	_clear(footer)
	content.add_child(_label("明码标价，想买就买。买的东西会先放进仓库，下一步再装上车。", 17, Pal.INK_SOFT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	content.add_child(grid)
	for id in PartsDB.SHOP_LIST:
		var price: int = PartsDB.info(id)["price"]
		grid.add_child(_card(id, _button("买（%d）" % price, func(): _buy(id), career["money"] >= price)))
	footer.add_child(_button("下一步：修理与装配", _draw_assembly))


func _buy(id: String) -> void:
	career["money"] -= PartsDB.info(id)["price"]
	career["inventory"].append(PartsDB.make(id))
	_draw_shop()


# ===================================================================== ③ 修理与装配
func _draw_assembly() -> void:
	phase = "assembly"
	title.text = "车库 ③ 修理与装配"
	_refresh_money()
	_clear(content)
	_clear(footer)
	var lo: Dictionary = career["loadout"]
	var slots := int(PartsDB.info(lo["parts"]["chassis"]["id"])["slots"])
	content.add_child(_label("固定槽", 22))
	for slot in ["boiler", "wheels", "suspension", "chassis"]:
		var p: Dictionary = lo["parts"][slot]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(_label("%s：%s　%s" % [PartsDB.SLOT_NAMES[slot], p["name"], _pips(p)], 20))
		var cost := PartsDB.repair_cost(p)
		if cost > 0:
			row.add_child(_button("修理（%d）" % cost, func(): _repair(p), career["money"] >= cost))
		for inv in career["inventory"]:
			if PartsDB.slot_of(inv["id"]) == slot:
				row.add_child(_button("换成 %s" % inv["name"], func(): _swap(slot, inv)))
		content.add_child(row)
	content.add_child(_label("装置槽（%d / %d）　按键依序是 J K L U I" % [lo["devices"].size(), slots], 22))
	for d in lo["devices"]:
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		row2.add_child(_label("%s　%s" % [d["name"], _pips(d)], 20))
		var c2 := PartsDB.repair_cost(d)
		if c2 > 0:
			row2.add_child(_button("修理（%d）" % c2, func(): _repair(d), career["money"] >= c2))
		row2.add_child(_button("卸下", func(): _unequip(d)))
		content.add_child(row2)
	content.add_child(_label("仓库", 22))
	if career["inventory"].is_empty():
		content.add_child(_label("（空的）", 18, Pal.INK_SOFT))
	for inv in career["inventory"]:
		var row3 := HBoxContainer.new()
		row3.add_theme_constant_override("separation", 10)
		row3.add_child(_label("%s（%s）　%s" % [inv["name"], PartsDB.SLOT_NAMES[PartsDB.slot_of(inv["id"])], _pips(inv)], 20))
		if PartsDB.slot_of(inv["id"]) == "device":
			row3.add_child(_button("装上", func(): _equip(inv), lo["devices"].size() < slots))
		row3.add_child(_button("卖掉（+%d）" % PartsDB.sell_price(inv["id"]), func(): _sell(inv)))
		content.add_child(row3)
	footer.add_child(_button("出发！下一段", _finish))


func _repair(p: Dictionary) -> void:
	career["money"] -= PartsDB.repair_cost(p)
	p["dur"] = p["max"]
	_draw_assembly()


func _swap(slot: String, inv: Dictionary) -> void:
	var lo: Dictionary = career["loadout"]
	career["inventory"].erase(inv)
	career["inventory"].append(lo["parts"][slot])
	lo["parts"][slot] = inv
	# 换成装置槽比较少的底盘 → 多出来的装置先收回仓库
	var slots := int(PartsDB.info(lo["parts"]["chassis"]["id"])["slots"])
	while lo["devices"].size() > slots:
		career["inventory"].append(lo["devices"].pop_back())
	_draw_assembly()


func _equip(inv: Dictionary) -> void:
	career["inventory"].erase(inv)
	career["loadout"]["devices"].append(inv)
	_draw_assembly()


func _unequip(d: Dictionary) -> void:
	career["loadout"]["devices"].erase(d)
	career["inventory"].append(d)
	_draw_assembly()


func _sell(inv: Dictionary) -> void:
	career["inventory"].erase(inv)
	career["money"] += PartsDB.sell_price(inv["id"])
	_draw_assembly()


func _finish() -> void:
	visible = false
	phase = ""
	finished.emit()


# ===================================================================== 每帧：对手的回合、自动测试
func _process(dt: float) -> void:
	if not visible:
		return
	ai_wait -= dt
	if phase == "auction" and ai_wait <= 0.0:
		var b := _current()
		if not b["me"]:
			_ai_decide(b)
		elif auto:
			if high + 10 <= mini(70, b["money"]) and randf() < 0.6:
				_raise(high + 10)
			else:
				_pass_turn()
	elif phase == "pick" and ai_wait <= 0.0 and pick_index < pick_order.size():
		var b2 := _bidder(pick_order[pick_index])
		if not b2["me"]:
			_ai_pick(b2)
		elif auto:
			_take(cards[0])
	elif auto and ai_wait <= 0.0:
		ai_wait = 0.5
		match phase:
			"shop":
				for id in ["wheels_wide", "firework"]:
					if career["money"] >= PartsDB.info(id)["price"]:
						_buy(id)
				_draw_assembly()
			"facility":
				_draw_assembly()
			"assembly":
				for inv in career["inventory"].duplicate():
					var s := PartsDB.slot_of(inv["id"])
					if s == "device":
						if career["loadout"]["devices"].size() < int(PartsDB.info(career["loadout"]["parts"]["chassis"]["id"])["slots"]):
							_equip(inv)
					elif career["inventory"].has(inv) and PartsDB.info(inv["id"])["rarity"] != "start":
						_swap(s, inv)
				for slot in career["loadout"]["parts"]:
					var p: Dictionary = career["loadout"]["parts"][slot]
					if PartsDB.repair_cost(p) > 0 and career["money"] >= PartsDB.repair_cost(p):
						_repair(p)
				print("GARAGE money=%d loadout=%s devices=%s inv=%s" % [career["money"],
					str(career["loadout"]["parts"].values().map(func(x): return x["id"])),
					str(career["loadout"]["devices"].map(func(x): return x["id"])),
					str(career["inventory"].map(func(x): return x["id"]))])
				_finish()
