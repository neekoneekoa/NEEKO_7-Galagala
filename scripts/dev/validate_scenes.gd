extends SceneTree

const SCENES := [
  "res://scenes/app/app.tscn",
  "res://scenes/editor/project_editor.tscn",
  "res://scenes/runtime/title_menu.tscn",
  "res://scenes/runtime/story_preview.tscn"
]


func _initialize() -> void:
  var failed := false
  for scene_path in SCENES:
    var scene := load(scene_path)
    if scene == null:
      push_error("Failed to load scene: %s" % scene_path)
      failed = true

  quit(1 if failed else 0)
