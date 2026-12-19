class_name ModelLibrary
extends RefCounted
## 读取 assets/models/ 里的 3D 模型（.glb），自动缩放、摆正，找不到就回传 null（用方块代替）。
## 每个模型的档名、大小、对齐方式见 assets/models/模型清单.md

const DIR := "res://assets/models/"

## size = 模型最长边缩放到几米；anchor = bottom（底部贴在安装点）或 center（中心在安装点）
## rot_y = 如果模型方向不对，在这里补转几度（车头要朝 -Z）
const SPECS := {
	"body": {"file": "car_body.glb", "size": 3.2, "anchor": "bottom", "rot_y": 0.0},
	"wheel": {"file": "wheel.glb", "size": 1.1, "anchor": "center", "rot_y": 0.0},
	"boiler": {"file": "boiler.glb", "size": 2.4, "anchor": "bottom", "rot_y": 0.0},
	"driver": {"file": "driver.glb", "size": 1.2, "anchor": "bottom", "rot_y": 0.0},
	"rocket": {"file": "device_rocket.glb", "size": 1.8, "anchor": "center", "rot_y": 0.0},
	"spring": {"file": "device_spring.glb", "size": 1.8, "anchor": "center", "rot_y": 0.0},
	"ram": {"file": "device_ram.glb", "size": 2.1, "anchor": "center", "rot_y": 0.0},
}


static func has_model(id: String) -> bool:
	if not SPECS.has(id):
		return false
	var path: String = DIR + SPECS[id]["file"]
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


## 回传一个包好的 Node3D（已缩放、已对齐），没有模型就回传 null
static func instance(id: String) -> Node3D:
	if not has_model(id):
		return null
	var spec: Dictionary = SPECS[id]
	var path: String = DIR + spec["file"]
	var scene: Node3D = null
	if ResourceLoader.exists(path):
		var ps = load(path)
		if ps is PackedScene:
			scene = ps.instantiate() as Node3D
	if scene == null and FileAccess.file_exists(path):
		# 编辑器还没导入时，直接在执行时读取 glb
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(path), state) == OK:
			scene = doc.generate_scene(state) as Node3D
	if scene == null:
		push_warning("模型读取失败：" + path)
		return null
	var root := Node3D.new()
	root.name = "model_" + id
	root.add_child(scene)
	scene.rotation_degrees.y = spec["rot_y"]
	# 自动缩放：最长边 = size
	var box := _aabb(scene, scene.transform)
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest > 0.0001:
		scene.scale *= spec["size"] / longest
	box = _aabb(scene, scene.transform)
	var c := box.get_center()
	if spec["anchor"] == "bottom":
		scene.position -= Vector3(c.x, box.position.y, c.z)
	else:
		scene.position -= c
	return root


## 模型在 root 空间里的包围盒
static func size_of(node: Node3D) -> AABB:
	return _aabb(node, Transform3D.IDENTITY)


static func _aabb(node: Node, xform: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var stack := [[node, xform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var x: Transform3D = item[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var b: AABB = x * (n as MeshInstance3D).mesh.get_aabb()
			out = b if first else out.merge(b)
			first = false
		for ch in n.get_children():
			if ch is Node3D:
				stack.append([ch, x * (ch as Node3D).transform])
	return out


## 找模型里叫 mount_xxx 的安装点（在 Blender 里放的空物件）
static func find_mounts(node: Node) -> Dictionary:
	var out := {}
	var stack := [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and String(n.name).to_lower().begins_with("mount_"):
			out[String(n.name).to_lower().substr(6)] = n
		for ch in n.get_children():
			stack.append(ch)
	return out
