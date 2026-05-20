extends SceneTree

const LibraryServiceRef = preload("res://scripts/core/library_service.gd")


func _initialize() -> void:
  var library = LibraryServiceRef.new()
  library.setup()

  var source_metadata: Dictionary = library.create_blank_project("Package Validation", "galagala")
  var source_id := String(source_metadata.get("id", ""))
  var imported_id := ""
  var imported_game_id := ""
  var failed := false

  var temp_asset_path := "user://package_validation_asset.txt"
  var temp_reference_path := "user://package_validation_reference.png"
  var temp_cover_path := "user://package_validation_cover.txt"
  var temp_package_path := "user://package_validation.gala-project"
  var temp_game_package_path := "user://package_validation.gala-game"
  _write_text_file(temp_asset_path, "galagala package validation asset")
  _write_reference_file(temp_reference_path)
  _write_text_file(temp_cover_path, "galagala package validation cover")

  var import_asset_result: Dictionary = library.import_project_asset(source_id, temp_asset_path, "background")
  if not import_asset_result.get("ok", false):
    push_error("Failed to import validation asset: %s" % import_asset_result.get("error", "unknown"))
    failed = true

  var import_reference_result: Dictionary = library.import_project_asset(source_id, temp_reference_path, "reference")
  if not import_reference_result.get("ok", false):
    push_error("Failed to import validation reference: %s" % import_reference_result.get("error", "unknown"))
    failed = true

  var source_project: Dictionary = library.load_project(source_id)
  var metadata: Dictionary = source_project.get("metadata", {})
  var story: Dictionary = source_project.get("story", {})
  var editor_state: Dictionary = source_project.get("editor_state", {})
  var assets: Dictionary = source_project.get("assets", {})
  var background_asset: Dictionary = import_asset_result.get("asset", {})
  var reference_asset: Dictionary = import_reference_result.get("asset", {})
  var cover_result: Dictionary = library.import_project_cover(source_id, temp_cover_path)
  if not cover_result.get("ok", false):
    push_error("Failed to import validation cover: %s" % cover_result.get("error", "unknown"))
    failed = true
  metadata["cover_path"] = String(cover_result.get("path", ""))
  metadata["reference_asset_id"] = String(reference_asset.get("id", ""))
  story["nodes"] = [
    {
      "id": "start",
      "type": "background",
      "name": "validation_background",
      "path": String(background_asset.get("path", "")),
      "next": "end"
    },
    {
      "id": "end",
      "type": "end",
      "title": "validation_end"
    }
  ]
  story["entry_node_id"] = "start"
  library.save_project(source_id, metadata, story, editor_state, assets)

  var package_payload := library.build_project_package(metadata, story, editor_state, assets)
  if not library.write_package_archive(temp_package_path, package_payload):
    push_error("Failed to write validation package.")
    failed = true

  var game_package_payload := library.build_game_package(metadata, story, assets)
  if not library.write_package_archive(temp_game_package_path, game_package_payload):
    push_error("Failed to write validation game package.")
    failed = true

  var imported_result: Dictionary = library.import_entry(temp_package_path)
  if not imported_result.get("ok", false):
    push_error("Failed to import validation package: %s" % imported_result.get("error", "unknown"))
    failed = true
  else:
    var imported_result_metadata: Dictionary = imported_result.get("metadata", {})
    imported_id = String(imported_result_metadata.get("id", ""))
    var imported_project: Dictionary = library.load_project(imported_id)
    var imported_metadata: Dictionary = imported_project.get("metadata", {})
    var imported_story: Dictionary = imported_project.get("story", {})
    var imported_assets: Dictionary = imported_project.get("assets", {})
    if imported_assets.get("backgrounds", []).is_empty():
      push_error("Imported package did not restore background assets.")
      failed = true
    if imported_assets.get("references", []).is_empty():
      push_error("Imported package did not restore reference assets.")
      failed = true
    if not FileAccess.file_exists(String(imported_metadata.get("cover_path", ""))):
      push_error("Imported package did not restore cover file.")
      failed = true
    var nodes: Array = imported_story.get("nodes", [])
    if nodes.is_empty() or not FileAccess.file_exists(String(nodes[0].get("path", ""))):
      push_error("Imported package did not rewrite story asset path to an extracted file.")
      failed = true

  var imported_game_result: Dictionary = library.import_entry(temp_game_package_path)
  if not imported_game_result.get("ok", false):
    push_error("Failed to import validation game package: %s" % imported_game_result.get("error", "unknown"))
    failed = true
  else:
    var imported_game_metadata: Dictionary = imported_game_result.get("metadata", {})
    imported_game_id = String(imported_game_metadata.get("id", ""))
    var imported_game: Dictionary = library.load_game(imported_game_id)
    var loaded_game_metadata: Dictionary = imported_game.get("metadata", {})
    var loaded_game_story: Dictionary = imported_game.get("story", {})
    var game_nodes: Array = loaded_game_story.get("nodes", [])
    if not FileAccess.file_exists(String(loaded_game_metadata.get("cover_path", ""))):
      push_error("Imported game package did not restore cover file.")
      failed = true
    if game_nodes.is_empty() or not FileAccess.file_exists(String(game_nodes[0].get("path", ""))):
      push_error("Imported game package did not rewrite story asset path to an extracted file.")
      failed = true

  if not imported_id.is_empty():
    library.delete_entry("project", imported_id)
  if not imported_game_id.is_empty():
    library.delete_entry("game", imported_game_id)
  if not source_id.is_empty():
    library.delete_entry("project", source_id)
  if FileAccess.file_exists(temp_asset_path):
    DirAccess.remove_absolute(temp_asset_path)
  if FileAccess.file_exists(temp_reference_path):
    DirAccess.remove_absolute(temp_reference_path)
  if FileAccess.file_exists(temp_cover_path):
    DirAccess.remove_absolute(temp_cover_path)
  if FileAccess.file_exists(temp_package_path):
    DirAccess.remove_absolute(temp_package_path)
  if FileAccess.file_exists(temp_game_package_path):
    DirAccess.remove_absolute(temp_game_package_path)

  quit(1 if failed else 0)


func _write_text_file(path: String, text: String) -> void:
  var file := FileAccess.open(path, FileAccess.WRITE)
  if file == null:
    push_error("Failed to write temp file: %s" % path)
    return
  file.store_string(text)


func _write_reference_file(path: String) -> void:
  var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
  image.fill(Color(0.84, 0.36, 0.72, 1.0))
  if image.save_png(path) != OK:
    push_error("Failed to write temp reference image: %s" % path)
