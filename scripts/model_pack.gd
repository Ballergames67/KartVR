class_name ModelPack
extends Resource
## Fertige Modelle eines Themas aus Blender. Name -> Mesh, "_lod" ist die grobe Fassung.

@export var meshes: Dictionary[String, ArrayMesh] = {}
