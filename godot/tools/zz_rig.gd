extends SceneTree
func _init() -> void:
	var sc: PackedScene = load("res://models/rigs/cowboy.glb")
	var n := sc.instantiate()
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var p: Node = sk
	while p != null:
		print("node ", p.name, " ", p.get_class(), " ", (p as Node3D).transform if p is Node3D else "")
		p = p.get_parent()
	for m in n.find_children("*", "MeshInstance3D", true, false): print("mesh ", m.name, " aabb ", (m as MeshInstance3D).get_aabb(), " parent ", m.get_parent().name)
	for i in sk.get_bone_count():
		print(i, " ", sk.get_bone_name(i), " parent=", sk.get_bone_parent(i), " grest=", sk.get_bone_global_rest(i).origin, " rot=", sk.get_bone_rest(i).basis.get_euler())
	quit()
