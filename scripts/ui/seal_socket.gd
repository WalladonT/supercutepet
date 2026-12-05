extends TextureRect
const Info = preload("res://scripts/ui/hover_info.gd")
const FILES = ["seal_tier_1_gray.png","seal_tier_2_blue.png","seal_tier_3_gold.png"]
var seal_id: String = ""
var tier: int = 0

func setup(id: String, tier_index: int, context: String = "Equipped") -> void:
	seal_id = id
	tier = tier_index
	texture = load("res://assets/seals/seal_empty.png" if id == "" else PetSeals.DATA[id].icon_path)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = Info.seal(id,tier,context)
	Info.enable_focus(self)

func _make_custom_tooltip(text: String) -> Object:
	return Info.panel(text)
