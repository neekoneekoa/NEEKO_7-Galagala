extends Control

const APP_SCENE_PATH := "res://scenes/app/app.tscn"
const PREVIEW_SCENE_PATH := "res://scenes/runtime/story_preview.tscn"
const KIND_GAME := "game"
const SAVE_SLOT_COUNT := 3
const LibraryServiceRef = preload("res://scripts/core/library_service.gd")

@onready var cover_image: TextureRect = %CoverImage
@onready var title_label: Label = %TitleLabel
@onready var author_label: Label = %AuthorLabel
@onready var description_label: Label = %DescriptionLabel
@onready var continue_button: Button = %ContinueButton
@onready var load_slot_1_button: Button = %LoadSlot1Button
@onready var load_slot_2_button: Button = %LoadSlot2Button
@onready var load_slot_3_button: Button = %LoadSlot3Button
@onready var settings_panel: PanelContainer = %SettingsPanel
@onready var status_label: Label = %StatusLabel

var library = LibraryServiceRef.new()
var load_buttons: Array[Button] = []
var first_existing_slot := 0


func _ready() -> void:
  library.setup()
  load_buttons = [load_slot_1_button, load_slot_2_button, load_slot_3_button]
  %NewGameButton.pressed.connect(_on_new_game_pressed)
  continue_button.pressed.connect(_on_continue_pressed)
  %SettingsButton.pressed.connect(_on_settings_pressed)
  %BackButton.pressed.connect(_on_back_pressed)
  for index in range(SAVE_SLOT_COUNT):
    var slot_index := index + 1
    load_buttons[index].pressed.connect(func() -> void: _start_game(slot_index))

  var metadata := SessionState.preview_metadata
  title_label.text = String(metadata.get("title", "未命名作品"))
  author_label.text = "作者：%s  /  版本：%s" % [
    String(metadata.get("author", "未署名")),
    String(metadata.get("version", "0.1.0"))
  ]
  description_label.text = String(metadata.get("description", "这个作品还没有简介。"))
  cover_image.texture = _load_texture(String(metadata.get("cover_path", "")))
  settings_panel.visible = false
  _refresh_load_slots()


func _refresh_load_slots() -> void:
  first_existing_slot = 0
  var slots := library.list_runtime_slots(KIND_GAME, SessionState.preview_project_id, SAVE_SLOT_COUNT)
  for index in range(SAVE_SLOT_COUNT):
    var slot: Dictionary = slots[index]
    var slot_index := index + 1
    if bool(slot.get("exists", false)):
      if first_existing_slot == 0:
        first_existing_slot = slot_index
      load_buttons[index].text = "读取存档 %d  ·  %s" % [slot_index, String(slot.get("summary", "已有存档"))]
      load_buttons[index].disabled = false
    else:
      load_buttons[index].text = "读取存档 %d  ·  空" % slot_index
      load_buttons[index].disabled = true
  continue_button.disabled = first_existing_slot == 0
  status_label.text = "选择新游戏或读取存档。"


func _on_new_game_pressed() -> void:
  _start_game(0)


func _on_continue_pressed() -> void:
  if first_existing_slot == 0:
    status_label.text = "当前还没有可继续的存档。"
    return
  _start_game(first_existing_slot)


func _start_game(slot_index: int) -> void:
  SessionState.request_load_slot(slot_index)
  get_tree().change_scene_to_file(PREVIEW_SCENE_PATH)


func _on_settings_pressed() -> void:
  settings_panel.visible = not settings_panel.visible


func _on_back_pressed() -> void:
  SessionState.clear_preview()
  get_tree().change_scene_to_file(APP_SCENE_PATH)


func _load_texture(path: String) -> Texture2D:
  if path.strip_edges().is_empty() or not FileAccess.file_exists(path):
    return null
  var image := Image.new()
  if image.load(path) != OK:
    return null
  return ImageTexture.create_from_image(image)
