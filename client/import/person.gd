@tool
extends EditorScenePostImport
## 人物模型导入时的最后一道：每张网格换成压紧的一包。做法和道理在 pack_person.gd。

const Packer := preload("res://import/pack_person.gd")
const Pack := preload("res://scripts/world3d/person_pack.gd")


func _post_import(scene: Node) -> Object:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh as ArrayMesh
		if mesh == null or mesh.get_surface_count() != 1:
			push_error("%s：%s 该正好是一个面片组" % [get_source_file(), mi.name])
			continue
		mi.set_meta(Pack.KEY, Packer.pack(mesh, str(mi.name), get_source_file().get_file().begins_with("folk_")))
		mi.mesh = null
	return scene
