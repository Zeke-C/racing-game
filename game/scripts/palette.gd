class_name Pal
extends RefCounted
## 维多利亚蒸汽朋克配色（暖色为主）

const PARCHMENT := Color("e9dcb8")
const PARCHMENT_DARK := Color("d6c39a")
const INK := Color("3b2a1a")
const INK_SOFT := Color("6b4a2b")
const BRASS := Color("c9a24a")
const COPPER := Color("b8733a")
const IRON := Color("3c3a38")
const WOOD := Color("6e4a2c")
const BLUEPRINT := Color("2f4f6f")
const OK := Color("4f8a3c")
const WARN := Color("d9a521")
const DANGER := Color("b8342a")
const STEAM := Color("cfe3ea")
const PLAYER := Color("b8432f")


static func mat(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m
