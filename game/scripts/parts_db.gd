class_name PartsDB
extends RefCounted
## 所有零件的资料。slot：boiler / wheels / suspension / chassis / device
## rarity：start（起始）/ common（杂货铺固定价）/ rare（只能竞标）
## 零件效果写在 CarSim 里，用 id 判断。

const PARTS := {
	# ---------- 锅炉 ----------
	"boiler_basic": {"name": "基础锅炉", "slot": "boiler", "rarity": "start", "dur": 3, "desc": "压力一般速度上涨"},
	"boiler_big": {"name": "大锅炉", "slot": "boiler", "rarity": "common", "price": 90, "dur": 4, "desc": "满压后撑 4 秒才爆缸（原本 2.5 秒）"},
	"boiler_high": {"name": "高压锅炉", "slot": "boiler", "rarity": "rare", "dur": 3, "desc": "压力涨快 40%，最高速 +8%；满压 1.8 秒就爆"},
	# ---------- 轮子 ----------
	"wheels_wood": {"name": "木轮", "slot": "wheels", "rarity": "start", "dur": 3, "desc": "一般"},
	"wheels_wide": {"name": "橡胶宽胎", "slot": "wheels", "rarity": "common", "price": 60, "dur": 3, "desc": "过弯更快（安全速度约 +15%），石板路也稳一点"},
	"wheels_bigfoot": {"name": "大脚轮", "slot": "wheels", "rarity": "rare", "dur": 5, "desc": "石板路不减速、不颠坏，撞木箱只小顿一下；最高速 -2%"},
	# ---------- 悬挂 ----------
	"susp_basic": {"name": "基础弹簧", "slot": "suspension", "rarity": "start", "dur": 3, "desc": "一般"},
	"susp_strong": {"name": "强化弹簧", "slot": "suspension", "rarity": "common", "price": 50, "dur": 4, "desc": "重落地更不容易受损"},
	"susp_hydraulic": {"name": "液压悬挂", "slot": "suspension", "rarity": "rare", "dur": 4, "desc": "石板路不减速、不颠坏，落地几乎不受损"},
	# ---------- 底盘 ----------
	"chassis_wood": {"name": "木底盘", "slot": "chassis", "rarity": "start", "dur": 3, "slots": 3, "desc": "3 个装置槽"},
	"chassis_iron": {"name": "铁底盘", "slot": "chassis", "rarity": "rare", "dur": 5, "slots": 4, "desc": "4 个装置槽，耐撞；最高速 -3%"},
	"chassis_alu": {"name": "铝骨底盘", "slot": "chassis", "rarity": "rare", "dur": 3, "slots": 5, "desc": "5 个装置槽，很轻：跳得更高、更远"},
	# ---------- 装置 ----------
	"rocket": {"name": "小火箭", "slot": "device", "rarity": "common", "price": 70, "dur": 3, "op": "点按", "desc": "1.6 秒加速，耗 35 蒸汽"},
	"spring": {"name": "弹簧跳板", "slot": "device", "rarity": "common", "price": 60, "dur": 3, "op": "点按", "desc": "原地弹起，耗 20 蒸汽"},
	"ram": {"name": "铁撞角", "slot": "device", "rarity": "common", "price": 60, "dur": 4, "op": "点按", "desc": "被动撞箱；按下冲撞 1 秒，耗 15"},
	"firework": {"name": "烟火喷射器", "slot": "device", "rarity": "common", "price": 45, "dur": 2, "op": "点按", "desc": "喷烟火，观众热度大涨，耗 10"},
	"coal_feeder": {"name": "加煤机", "slot": "device", "rarity": "common", "price": 55, "dur": 3, "op": "按住", "desc": "按住时压力涨快 2.5 倍"},
	"water_cooler": {"name": "喷水降温器", "slot": "device", "rarity": "common", "price": 60, "dur": 3, "op": "点按", "desc": "所有装置立刻冷却，压力 -25"},
	"repair_kit": {"name": "修理工具箱", "slot": "device", "rarity": "common", "price": 80, "dur": 2, "op": "点按", "desc": "停车 1.5 秒，修好最坏零件 1 格"},
	"big_rocket": {"name": "大火箭", "slot": "device", "rarity": "rare", "dur": 3, "op": "按住", "desc": "按住持续强力推进（比小火箭更快），每秒耗 22 蒸汽"},
	"glider": {"name": "滑翔翼", "slot": "device", "rarity": "rare", "dur": 2, "op": "按住", "desc": "腾空时按住滑翔，飞得更远；地上张开会刮破"},
}

const RARE_POOL := ["boiler_high", "wheels_bigfoot", "susp_hydraulic", "chassis_iron", "chassis_alu", "big_rocket", "glider"]
const SHOP_LIST := ["wheels_wide", "susp_strong", "boiler_big", "rocket", "spring", "ram", "firework", "coal_feeder", "water_cooler", "repair_kit"]
const SLOT_NAMES := {"boiler": "锅炉", "wheels": "轮子", "suspension": "悬挂", "chassis": "底盘", "device": "装置"}


static func make(id: String) -> Dictionary:
	var p: Dictionary = PARTS[id]
	var d := {"id": id, "name": p["name"], "dur": p["dur"], "max": p["dur"]}
	if p["slot"] == "device":
		d["op"] = p["op"]
		d["desc"] = p["desc"]
		d["heat"] = 0.0
	return d


static func info(id: String) -> Dictionary:
	return PARTS[id]


static func slot_of(id: String) -> String:
	return PARTS[id]["slot"]


## 卖掉能拿回多少钱
static func sell_price(id: String) -> int:
	var p: Dictionary = PARTS[id]
	if p["rarity"] == "rare":
		return Tuning.RARE_SELL
	return int(p.get("price", 20) / 2)


## 修理费：每格 Tuning.REPAIR_PER_PIP 金币
static func repair_cost(part: Dictionary) -> int:
	return (part["max"] - part["dur"]) * Tuning.REPAIR_PER_PIP
