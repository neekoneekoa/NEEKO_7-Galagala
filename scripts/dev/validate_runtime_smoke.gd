extends SceneTree

const APP_SCENE_PATH := "res://scenes/app/app.tscn"
const EDITOR_SCENE_PATH := "res://scenes/editor/project_editor.tscn"
const TITLE_MENU_SCENE_PATH := "res://scenes/runtime/title_menu.tscn"
const STORY_PREVIEW_SCENE_PATH := "res://scenes/runtime/story_preview.tscn"

const LibraryServiceRef = preload("res://scripts/core/library_service.gd")


func _initialize() -> void:
  var failed := false
  var library = LibraryServiceRef.new()
  var session_state: Node = root.get_node("SessionState")
  library.setup()

  var metadata: Dictionary = library.create_blank_project("Runtime Smoke", "galagala")
  var project_id := String(metadata.get("id", ""))
  if project_id.is_empty():
    push_error("Failed to create smoke-test project.")
    quit(1)
    return

  var project_payload: Dictionary = library.load_project(project_id)
  var project_metadata: Dictionary = project_payload.get("metadata", {})
  var story: Dictionary = project_payload.get("story", {})
  var editor_state: Dictionary = project_payload.get("editor_state", {})

  session_state.open_project(project_id)
  failed = await _instantiate_and_check(
    EDITOR_SCENE_PATH,
    func(instance: Node) -> bool:
      var story_graph := instance.find_child("StoryGraph", true, false)
      var library_list := instance.find_child("LibraryList", true, false)
      var node_id_value := instance.find_child("NodeIdValue", true, false)
      var meta_title := instance.find_child("MetaTitle", true, false)
      return story_graph is GraphEdit and library_list is ItemList and library_list.item_count >= 0 and node_id_value is LineEdit and meta_title is Label
  ) or failed

  session_state.open_preview(project_id, project_metadata, story, editor_state, "project")
  failed = await _instantiate_and_check(
    STORY_PREVIEW_SCENE_PATH,
    func(instance: Node) -> bool:
      var title_label := instance.find_child("TitleLabel", true, false)
      var body_label := instance.find_child("BodyLabel", true, false)
      return title_label is Label and body_label is Label and not title_label.text.is_empty()
  ) or failed

  session_state.open_preview(project_id, project_metadata, story, {}, "game")
  failed = await _instantiate_and_check(
    TITLE_MENU_SCENE_PATH,
    func(instance: Node) -> bool:
      var title_label := instance.find_child("TitleLabel", true, false)
      var continue_button := instance.find_child("ContinueButton", true, false)
      return title_label is Label and continue_button is Button and not title_label.text.is_empty()
  ) or failed

  failed = await _instantiate_and_check(
    APP_SCENE_PATH,
    func(instance: Node) -> bool:
      var tabs := instance.find_child("LibraryTabs", true, false)
      var open_button := instance.find_child("OpenButton", true, false)
      return tabs is TabContainer and open_button is Button
  ) or failed

  session_state.clear_preview()
  session_state.clear_project()
  library.delete_entry("project", project_id)
  quit(1 if failed else 0)


func _instantiate_and_check(scene_path: String, validator: Callable) -> bool:
  var packed_scene := load(scene_path)
  if packed_scene is not PackedScene:
    push_error("Failed to load packed scene: %s" % scene_path)
    return true

  var instance: Node = packed_scene.instantiate()
  if instance == null:
    push_error("Failed to instantiate scene: %s" % scene_path)
    return true

  root.add_child(instance)
  await process_frame
  var failed := not bool(validator.call(instance))
  if failed:
    push_error("Smoke validation failed for scene: %s" % scene_path)
  instance.queue_free()
  await process_frame
  return failed
