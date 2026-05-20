extends Node

var current_project_id := ""
var preview_project_id := ""
var preview_metadata: Dictionary = {}
var preview_story: Dictionary = {}
var preview_editor_state: Dictionary = {}
var preview_origin := "project"
var requested_load_slot := 0


func open_project(project_id: String) -> void:
  current_project_id = project_id


func open_preview(project_id: String, metadata: Dictionary, story: Dictionary, editor_state: Dictionary, origin: String = "project") -> void:
  preview_project_id = project_id
  preview_metadata = metadata.duplicate(true)
  preview_story = story.duplicate(true)
  preview_editor_state = editor_state.duplicate(true)
  preview_origin = origin
  requested_load_slot = 0


func request_load_slot(slot_index: int) -> void:
  requested_load_slot = slot_index


func clear_project() -> void:
  current_project_id = ""


func clear_preview() -> void:
  preview_project_id = ""
  preview_metadata = {}
  preview_story = {}
  preview_editor_state = {}
  preview_origin = "project"
  requested_load_slot = 0
