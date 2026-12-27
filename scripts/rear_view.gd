class_name RearView
extends Node3D
## Eine Kamera nach hinten für alle drei Spiegel. Kleines Bild, kurze Sicht, nur jedes zweite Bild neu gezeichnet.
## Als Kind ans eigene Kart hängen, setup() aufrufen und mit active an- und ausschalten.

const SIZE := Vector2i(640, 176)
## Alle wie viele Bilder neu gezeichnet wird. 1 = immer.
const EVERY := 2
## Alles auf dieser Ebene fehlt im Spiegel (eigenes Kart, Anzeige, Menü).
const HIDDEN_LAYER := 20
const MAIN_ONLY := 1 << (HIDDEN_LAYER - 1)
## Grobe Fassungen, die nur der Spiegel zeichnet
const MIRROR_ONLY := 1 << 18

var active := true:
	set(value):
		active = value
		if _view:
			_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		Mirror.show_view(_view.get_texture() if value and _view else null)
var _view: SubViewport
var _camera: Camera3D
var _count := 0


func setup() -> void:
	_view = SubViewport.new()
	_view.size = SIZE
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.positional_shadow_atlas_size = 0
	_view.mesh_lod_threshold = 4.0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_camera = Camera3D.new()
	_camera.fov = 26.0
	_camera.near = 0.3
	_camera.far = 75.0
	_camera.cull_mask = 0xFFFFF & ~MAIN_ONLY
	_view.add_child(_camera)
	_camera.make_current()
	active = true


## Nimmt ein Modell mit allen Kindern aus dem Spiegelbild heraus.
static func hide_from_mirror(node: Node) -> void:
	if node is VisualInstance3D:
		node.layers = MAIN_ONLY
	for child in node.get_children():
		hide_from_mirror(child)


func _process(_delta: float) -> void:
	if not active or not is_visible_in_tree():
		return
	_count += 1
	if _count % EVERY:
		return
	# Schaut vom Fahrersitz nach hinten.
	_camera.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.45, 0.5))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
