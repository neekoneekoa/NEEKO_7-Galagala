extends SceneTree

const EDITOR_SCENE_PATH := "res://scenes/editor/project_editor.tscn"
const LibraryServiceRef = preload("res://scripts/core/library_service.gd")
const TEST_SIZES := [
  Vector2i(1366, 768),
  Vector2i(1600, 900),
  Vector2i(1920, 1080),
]


func _initialize() -> void:
  var library = LibraryServiceRef.new()
  var session_state: Node = root.get_node("SessionState")
  library.setup()

  var metadata: Dictionary = library.create_blank_project("Layout Inspect", "galagala")
  var project_id := String(metadata.get("id", ""))
  if project_id.is_empty():
    push_error("Failed to create layout inspection project")
    quit(1)
    return

  session_state.open_project(project_id)

  var packed_scene := load(EDITOR_SCENE_PATH)
  if packed_scene is not PackedScene:
    push_error("Failed to load editor scene")
    quit(1)
    return

  for test_size in TEST_SIZES:
    root.size = test_size
    var instance: Node = packed_scene.instantiate()
    root.add_child(instance)
    await process_frame
    await process_frame
    await process_frame
    await process_frame
    await process_frame

    var node_card := instance.find_child("NodeCard", true, false)
    var header_card := instance.find_child("HeaderCard", true, false)
    var node_editor_card := instance.find_child("NodeEditorCard", true, false)
    var meta_card := instance.find_child("MetaCard", true, false)
    var bottom_card := instance.find_child("BottomNodeCard", true, false)
    var library_list := instance.find_child("LibraryList", true, false)
    var node_body := instance.find_child("BottomNodeBody", true, false)

    print("--- size=%s ---" % [test_size])
    print("HeaderCard visible=%s pos=%s size=%s min=%s" % [header_card.visible if header_card else "nil", header_card.global_position if header_card else "nil", header_card.size if header_card else "nil", header_card.custom_minimum_size if header_card else "nil"])
    print("NodeCard visible=%s pos=%s size=%s min=%s" % [node_card.visible if node_card else "nil", node_card.global_position if node_card else "nil", node_card.size if node_card else "nil", node_card.custom_minimum_size if node_card else "nil"])
    print("NodeEditorCard visible=%s pos=%s size=%s min=%s" % [node_editor_card.visible if node_editor_card else "nil", node_editor_card.global_position if node_editor_card else "nil", node_editor_card.size if node_editor_card else "nil", node_editor_card.custom_minimum_size if node_editor_card else "nil"])
    print("MetaCard visible=%s pos=%s size=%s min=%s" % [meta_card.visible if meta_card else "nil", meta_card.global_position if meta_card else "nil", meta_card.size if meta_card else "nil", meta_card.custom_minimum_size if meta_card else "nil"])
    print("BottomNodeCard visible=%s pos=%s size=%s min=%s" % [bottom_card.visible if bottom_card else "nil", bottom_card.global_position if bottom_card else "nil", bottom_card.size if bottom_card else "nil", bottom_card.custom_minimum_size if bottom_card else "nil"])
    print("LibraryList visible=%s pos=%s size=%s min=%s" % [library_list.visible if library_list else "nil", library_list.global_position if library_list else "nil", library_list.size if library_list else "nil", library_list.custom_minimum_size if library_list else "nil"])
    print("BottomNodeBody visible=%s pos=%s size=%s modulate=%s" % [node_body.visible if node_body else "nil", node_body.global_position if node_body else "nil", node_body.size if node_body else "nil", node_body.modulate if node_body else "nil"])

    instance.queue_free()
    await process_frame

  session_state.clear_project()
  library.delete_entry("project", project_id)
  quit()
