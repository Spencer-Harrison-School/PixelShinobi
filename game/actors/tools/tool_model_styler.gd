class_name ToolModelStyler
extends RefCounted
## T-094/T-095: swap a tool model's imported glTF materials for the game's banded StylizedMaterial.
## Shared by the Shader Lab's tools stage and ToolMount.


static func stylize(root: Node, profile: VisualStyleProfile = null) -> void:
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := m as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for s: int in range(mesh_instance.mesh.get_surface_count()):
			var src := mesh_instance.mesh.surface_get_material(s) as BaseMaterial3D
			if src == null:
				continue
			var mat := StylizedMaterial.new()
			# Metals keep their diffuse here: with no reflections to show, a metallic toon surface
			# goes black. A specular band gives the steel its glint instead.
			mat.base_color = src.albedo_color
			mat.specular_intensity = 0.8 if src.metallic > 0.5 else 0.0
			if profile != null:
				mat.apply_profile(profile)
			mesh_instance.set_surface_override_material(s, mat)
