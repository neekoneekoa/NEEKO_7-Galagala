extends ItemList
class_name AssetLibraryList

signal asset_activated(asset: Dictionary)
signal asset_selected(asset: Dictionary)
signal asset_context_requested(asset: Dictionary, screen_position: Vector2)

var asset_entries: Array = []


func set_assets(entries: Array) -> void:
  asset_entries = entries.duplicate(true)
  clear()
  var index := 0
  for asset in asset_entries:
    if asset is Dictionary:
      var asset_name := String(asset.get("name", "Unnamed"))
      var icon := _build_asset_icon(asset)
      add_item(_format_asset_label(asset_name), icon)
      set_item_tooltip(index, "%s\n%s" % [asset_name, String(asset.get("path", ""))])
      index += 1


func get_asset(index: int) -> Dictionary:
  if index < 0 or index >= asset_entries.size():
    return {}
  var asset: Variant = asset_entries[index]
  return asset if asset is Dictionary else {}


func _ready() -> void:
  allow_reselect = true
  select_mode = SELECT_SINGLE
  icon_mode = ICON_MODE_TOP
  fixed_icon_size = Vector2i(92, 92)
  fixed_column_width = 132
  same_column_width = true
  max_columns = 3
  item_selected.connect(_emit_selected)
  item_activated.connect(_emit_activated)


func _emit_selected(index: int) -> void:
  asset_selected.emit(get_asset(index))


func _emit_activated(index: int) -> void:
  asset_activated.emit(get_asset(index))


func _get_drag_data(at_position: Vector2) -> Variant:
  var index := get_item_at_position(at_position, true)
  if index < 0:
    return null
  var asset := get_asset(index)
  if asset.is_empty():
    return null
  var preview := TextureRect.new()
  preview.custom_minimum_size = Vector2(92, 92)
  preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  preview.texture = _build_asset_icon(asset)
  set_drag_preview(preview)
  return {
    "kind": "asset",
    "asset": asset
  }


func _gui_input(event: InputEvent) -> void:
  if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
    var index := get_item_at_position(event.position, true)
    if index < 0:
      return
    select(index)
    asset_selected.emit(get_asset(index))
    asset_context_requested.emit(get_asset(index), get_screen_position() + event.position)


func _format_asset_label(asset_name: String) -> String:
  if asset_name.length() <= 18:
    return asset_name
  return "%s...\n%s" % [asset_name.substr(0, 10), asset_name.substr(10, min(asset_name.length() - 10, 8))]


func _build_asset_icon(asset: Dictionary) -> Texture2D:
  var canvas := Image.create(92, 92, false, Image.FORMAT_RGBA8)
  canvas.fill(Color(0, 0, 0, 0))
  _fill_rect(canvas, Rect2i(8, 6, 68, 80), Color(0.97, 0.955, 0.93, 1.0))
  _fill_rect(canvas, Rect2i(10, 8, 64, 76), Color(0.993, 0.988, 0.976, 1.0))
  _fill_rect(canvas, Rect2i(66, 6, 18, 18), Color(0.91, 0.96, 0.95, 1.0))
  _fill_rect(canvas, Rect2i(70, 10, 10, 10), Color(0.99, 0.99, 0.985, 1.0))
  _fill_rect(canvas, Rect2i(10, 70, 64, 8), _badge_color(String(asset.get("type", ""))))

  var thumbnail := _load_thumbnail(String(asset.get("path", "")))
  if thumbnail != null:
    var thumbnail_image := thumbnail.get_image()
    if thumbnail_image != null:
      canvas.blit_rect(thumbnail_image, Rect2i(Vector2i.ZERO, thumbnail_image.get_size()), Vector2i(14, 12))
  else:
    _draw_generic_symbol(canvas, String(asset.get("type", "")))

  return ImageTexture.create_from_image(canvas)


func _load_thumbnail(path: String) -> Texture2D:
  if path.is_empty():
    return null
  var extension := path.get_extension().to_lower()
  if extension not in ["png", "jpg", "jpeg", "webp"]:
    return null
  if not FileAccess.file_exists(path):
    return null

  var image := Image.new()
  if image.load(path) != OK:
    return null

  image.resize(56, 56, Image.INTERPOLATE_LANCZOS)
  return ImageTexture.create_from_image(image)


func _draw_generic_symbol(canvas: Image, asset_type: String) -> void:
  var accent := _badge_color(asset_type)
  match asset_type:
    "bgm", "voice", "sfx":
      _fill_rect(canvas, Rect2i(24, 22, 6, 28), accent)
      _fill_rect(canvas, Rect2i(30, 18, 20, 6), accent)
      _fill_rect(canvas, Rect2i(44, 24, 6, 22), accent)
      _fill_rect(canvas, Rect2i(26, 48, 10, 10), accent.darkened(0.18))
      _fill_rect(canvas, Rect2i(44, 44, 10, 10), accent.darkened(0.18))
    "reference", "ui", "video":
      _fill_rect(canvas, Rect2i(22, 18, 36, 28), accent)
      _fill_rect(canvas, Rect2i(26, 22, 28, 20), Color(0.99, 0.985, 0.97, 1.0))
      _fill_rect(canvas, Rect2i(30, 40, 18, 12), accent.darkened(0.12))
    _:
      _fill_rect(canvas, Rect2i(20, 20, 40, 30), accent)
      _fill_rect(canvas, Rect2i(24, 24, 32, 22), Color(0.99, 0.985, 0.97, 1.0))
      _fill_rect(canvas, Rect2i(28, 42, 24, 10), accent.darkened(0.12))


func _badge_color(asset_type: String) -> Color:
  match asset_type:
    "background":
      return Color(0.58, 0.78, 0.68, 1.0)
    "character":
      return Color(0.89, 0.67, 0.52, 1.0)
    "expression":
      return Color(0.96, 0.58, 0.63, 1.0)
    "cg":
      return Color(0.82, 0.62, 0.87, 1.0)
    "reference":
      return Color(0.64, 0.72, 0.9, 1.0)
    "bgm":
      return Color(0.48, 0.76, 0.84, 1.0)
    "voice":
      return Color(0.41, 0.69, 0.9, 1.0)
    "sfx":
      return Color(0.35, 0.58, 0.78, 1.0)
    "ui":
      return Color(0.92, 0.78, 0.46, 1.0)
    "video":
      return Color(0.56, 0.56, 0.72, 1.0)
    _:
      return Color(0.7, 0.7, 0.7, 1.0)


func _fill_rect(image: Image, rect: Rect2i, color: Color) -> void:
  image.fill_rect(rect, color)
