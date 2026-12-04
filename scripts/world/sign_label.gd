class_name SignLabel
extends Label3D
## Text that sits flush on a sign. It shrinks to fit `fit` (metres, 0 = no limit) whenever its
## text changes, and can draw its own backing plate sized to the text, so writing never spills
## over the edge of its board or floats in the air.

var fit := Vector2.ZERO          # largest width and height the text may take
var base_pixel := 0.01           # size the text would like to have
var plate_color := Color(0, 0, 0, 0)
var plate_pad := Vector2(0.08, 0.05)
var plate_depth := 0.04
var plate_size := Vector2.ZERO   # fixed board size; zero = sized to the text
var _plate: MeshInstance3D
var _last := "\u0001"
var _last_fit := Vector2(-1, -1)


func _ready() -> void:
	refit()


func _process(_delta: float) -> void:
	if text != _last or fit != _last_fit:
		refit()


## Measure the text at its font size and scale it to fit; resize the plate behind it.
func refit() -> void:
	_last = text
	_last_fit = fit
	var f: Font = font if font != null else ThemeDB.fallback_font
	var sz := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size) if text != "" else Vector2.ZERO
	sz += Vector2(outline_size, outline_size)
	var px := base_pixel
	if sz.x > 0.0 and fit.x > 0.0:
		px = minf(px, fit.x / sz.x)
	if sz.y > 0.0 and fit.y > 0.0:
		px = minf(px, fit.y / sz.y)
	pixel_size = px
	if plate_color.a > 0.0:
		if _plate == null:
			_plate = MeshInstance3D.new()
			_plate.material_override = Build.mat(plate_color)
			add_child(_plate)
		_plate.visible = text != ""
		var w := snappedf(sz.x * px + plate_pad.x * 2.0, 0.02)
		var h := snappedf(sz.y * px + plate_pad.y * 2.0, 0.02)
		if plate_size != Vector2.ZERO:
			w = plate_size.x
			h = plate_size.y
		_plate.mesh = Build.box_mesh(Vector3(maxf(w, 0.1), maxf(h, 0.06), plate_depth))
		_plate.position = Vector3(0, 0, -plate_depth / 2.0 - 0.004)
