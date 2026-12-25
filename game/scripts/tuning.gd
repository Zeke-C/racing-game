class_name Tuning
extends RefCounted
## 主要数值集中在这里，想调手感 / 经济就改这个档案。
## 零件价格和耐久在 parts_db.gd；对手速度在 broadcast.gd 的 RIVALS。

# ---------- 经济 ----------
const START_MONEY := 50                 # 开局金币
const PLACE_BONUS := [40, 30, 20, 10]   # 完赛名次奖金
const TIPS_MAX := 80.0                  # 一段最多拿多少观众打赏
const REPAIR_PER_PIP := 15              # 修理一格耐久的价钱
const RARE_SELL := 40                   # 稀有零件卖掉的价钱（普通零件 = 半价）

# ---------- 对手（AI） ----------
const RIVAL_INCOME := 120               # 每段基本收入（另加名次奖金）
const RIVAL_INCOME_RANDOM := 60         # 再加 0～这个数的随机收入
const RIVAL_PART_SPEEDUP := 0.012       # 对手每拿到一个稀有零件，速度倍率 +这个数
const AI_VALUE_MIN := 30                # 对手对每个零件的“想要程度”范围（影响出价）
const AI_VALUE_MAX := 140
const AI_RICH_MONEY := 250.0           # 对手手上有这么多钱时出价正常；钱越多出价越高

# ---------- 锅炉 ----------
const BOILER_REGEN := 11.0              # 每秒压力上涨
const EXPLODE_HOLD := 2.5               # 满压后几秒爆缸

# ---------- 地面 ----------
const COBBLE_SLOW_DAMAGED := 0.65       # 石板路速度倍率（悬挂坏掉时）
const COBBLE_SLOW_OK := 0.88            # 石板路速度倍率（悬挂完好时）

# ---------- 装置 ----------
const ROCKET_COST := 35.0               # 小火箭耗蒸汽
const ROCKET_TIME := 1.6                # 小火箭持续秒数
const ROCKET_TOP := 7.0                 # 小火箭额外最高速（m/s）
const RAM_CHARGE_TOP := 6.0             # 铁撞角冲撞额外最高速
const BIG_ROCKET_COST := 22.0           # 大火箭每秒耗蒸汽
const BIG_ROCKET_TOP := 13.0            # 大火箭额外最高速
const SPRING_COST := 20.0
const SPRING_VY := 9.0
