extends ItemList
class_name AssetLibraryList

signal asset_activated(asset: Dictionary)
signal asset_selected(asset: Dictionary)

var asset_entries: Array = []


func set_assets(entries: Array) -> void:
  asset_entries = entries.duplicate(true)
  clear()
  for asset in asset_entries:
    if asset is Dictionary:
      add_item("%s  ·  %s" % [String(asset.get("name", "Unnamed")), String(asset.get("source_file", ""))])


func get_asset(index: int) -> Dictionary:
  if index < 0 or index >= asset_entries.size():
    return {}
  var asset: Variant = asset_entries[index]
  return asset if asset is Dictionary else {}


func _ready() -> void:
  allow_reselect = true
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
  var preview := Label.new()
  preview.text = String(asset.get("name", "Asset"))
  set_drag_preview(preview)
  return {
    "kind": "asset",
    "asset": asset
  }
