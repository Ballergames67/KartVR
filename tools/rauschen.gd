extends SceneTree
## Erzeugt shaders/noise.res: gleichverteiltes Rauschen mit Verkleinerungsstufen für Boden, Straße, Himmel und Wasser.
## Aufruf: godot --headless --path . --xr-mode off -s tools/rauschen.gd
const SIZE := 256

func _initialize() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var data := PackedByteArray()
	for i in SIZE * SIZE:
		data.append(random.randi() % 256)
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, data)
	image.generate_mipmaps()
	print("gespeichert: ", error_string(ResourceSaver.save(ImageTexture.create_from_image(image), "res://shaders/noise.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
