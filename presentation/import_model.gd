@tool
extends EditorScenePostImport
# Godot вызывает это сам для каждого .glb, который попал в проект
# (включено в project.godot, раздел importer_defaults).

func _post_import(scene: Node) -> Object:
	ModelDresser.dress(scene)
	scene.set_script(preload("res://presentation/world/map_thing.gd"))
	scene.set("radius", ModelDresser.footprint(scene))
	return scene
