extends Control

const EDITOR_SCENE_PATH := "res://scenes/editor/project_editor.tscn"
const APP_SCENE_PATH := "res://scenes/app/app.tscn"
const TITLE_MENU_SCENE_PATH := "res://scenes/runtime/title_menu.tscn"
const KIND_PROJECT := "project"
const KIND_GAME := "game"
const SAVE_SLOT_COUNT := 3
const AUTO_PLAY_DELAY := 1.8
const FAST_FORWARD_DELAY := 0.28
const TEXT_SPEED := 42.0
const LibraryServiceRef = preload("res://scripts/core/library_service.gd")

@onready var title_label: Label = %TitleLabel
@onready var background_image: TextureRect = %BackgroundImage
@onready var character_image: TextureRect = %CharacterImage
@onready var bgm_player: AudioStreamPlayer = %BgmPlayer
@onready var current_background_label: Label = %CurrentBackgroundLabel
@onready var current_character_label: Label = %CurrentCharacterLabel
@onready var current_bgm_label: Label = %CurrentBgmLabel
@onready var speaker_label: Label = %SpeakerLabel
@onready var body_label: Label = %BodyLabel
@onready var status_label: Label = %StatusLabel
@onready var continue_button: Button = %ContinueButton
@onready var choice_buttons: VBoxContainer = %ChoiceButtons
@onready var ending_label: Label = %EndingLabel
@onready var save_slot_1_button: Button = %SaveSlot1Button
@onready var save_slot_2_button: Button = %SaveSlot2Button
@onready var save_slot_3_button: Button = %SaveSlot3Button
@onready var load_slot_1_button: Button = %LoadSlot1Button
@onready var load_slot_2_button: Button = %LoadSlot2Button
@onready var load_slot_3_button: Button = %LoadSlot3Button
@onready var auto_play_button: Button = %AutoPlayButton
@onready var fast_forward_button: Button = %FastForwardButton
@onready var history_button: Button = %HistoryButton
@onready var settings_button: Button = %SettingsButton
@onready var dialogue_panel: PanelContainer = $DialoguePanel
@onready var history_card: PanelContainer = %HistoryCard
@onready var history_list: ItemList = %HistoryList
@onready var save_card: PanelContainer = %SaveCard
@onready var settings_card: PanelContainer = %SettingsCard
@onready var auto_delay_slider: HSlider = %AutoDelaySlider
@onready var fast_delay_slider: HSlider = %FastDelaySlider
@onready var text_speed_slider: HSlider = %TextSpeedSlider
@onready var bgm_volume_slider: HSlider = %BgmVolumeSlider
@onready var auto_delay_value: Label = %AutoDelayValue
@onready var fast_delay_value: Label = %FastDelayValue
@onready var text_speed_value: Label = %TextSpeedValue
@onready var bgm_volume_value: Label = %BgmVolumeValue
@onready var show_save_panel_check: CheckBox = %ShowSavePanelCheck
@onready var show_history_panel_check: CheckBox = %ShowHistoryPanelCheck
@onready var mute_bgm_button: Button = %MuteBgmButton
@onready var auto_play_timer: Timer = %AutoPlayTimer
@onready var fast_forward_timer: Timer = %FastForwardTimer
@onready var text_reveal_timer: Timer = %TextRevealTimer

var library = LibraryServiceRef.new()
var metadata: Dictionary = {}
var story: Dictionary = {}
var node_map := {}
var current_node_id := ""
var save_buttons: Array[Button] = []
var load_buttons: Array[Button] = []
var history_entries: Array[Dictionary] = []
var auto_play_enabled := false
var fast_forward_enabled := false
var bgm_muted := false
var auto_play_delay := AUTO_PLAY_DELAY
var fast_forward_delay := FAST_FORWARD_DELAY
var text_speed := TEXT_SPEED
var bgm_volume := 0.8
var is_revealing_text := false
var dialogue_full_text := ""
var dialogue_next_text := ""
var visual_state := {
  "background": "",
  "background_path": "",
  "character": "",
  "character_path": "",
  "bgm": "",
  "bgm_path": "",
}


func _ready() -> void:
  library.setup()
  save_buttons = [save_slot_1_button, save_slot_2_button, save_slot_3_button]
  load_buttons = [load_slot_1_button, load_slot_2_button, load_slot_3_button]
  %BackButton.pressed.connect(_on_back_pressed)
  continue_button.pressed.connect(_on_continue_pressed)
  auto_play_button.pressed.connect(_toggle_auto_play)
  fast_forward_button.pressed.connect(_toggle_fast_forward)
  history_button.pressed.connect(_toggle_history)
  settings_button.pressed.connect(_toggle_settings)
  dialogue_panel.gui_input.connect(_on_dialogue_panel_gui_input)
  auto_play_timer.timeout.connect(_on_auto_play_timeout)
  fast_forward_timer.timeout.connect(_on_fast_forward_timeout)
  text_reveal_timer.timeout.connect(_on_text_reveal_timeout)
  auto_delay_slider.value_changed.connect(_on_auto_delay_changed)
  fast_delay_slider.value_changed.connect(_on_fast_delay_changed)
  text_speed_slider.value_changed.connect(_on_text_speed_changed)
  bgm_volume_slider.value_changed.connect(_on_bgm_volume_changed)
  mute_bgm_button.pressed.connect(_toggle_bgm_mute)
  show_save_panel_check.toggled.connect(_on_show_save_panel_toggled)
  show_history_panel_check.toggled.connect(_on_show_history_panel_toggled)
  for index in range(SAVE_SLOT_COUNT):
    var slot_index := index + 1
    save_buttons[index].pressed.connect(func() -> void: _save_slot(slot_index))
    load_buttons[index].pressed.connect(func() -> void: _load_slot(slot_index))
  metadata = SessionState.preview_metadata.duplicate(true)
  story = SessionState.preview_story.duplicate(true)
  %BackButton.text = "返回编辑器" if SessionState.preview_origin == "project" else "返回首页"
  _build_node_map()
  title_label.text = String(metadata.get("title", "未命名作品"))
  _apply_cover_as_initial_background()
  history_card.visible = false
  settings_card.visible = false
  show_save_panel_check.button_pressed = true
  show_history_panel_check.button_pressed = false
  auto_delay_slider.value = auto_play_delay
  fast_delay_slider.value = fast_forward_delay
  text_speed_slider.value = text_speed
  bgm_volume_slider.value = bgm_volume
  _apply_bgm_volume()
  _refresh_settings_labels()
  current_node_id = _resolve_entry_node_id()
  if current_node_id.is_empty():
    _set_status("当前工程没有可预览的节点。")
    _refresh_save_slots()
    return
  _show_node(current_node_id)
  _refresh_save_slots()
  if SessionState.requested_load_slot > 0:
    var slot_index := SessionState.requested_load_slot
    SessionState.request_load_slot(0)
    _load_slot(slot_index)


func _build_node_map() -> void:
  node_map.clear()
  var nodes: Array = story.get("nodes", [])
  for node in nodes:
    if node is Dictionary:
      node_map[String(node.get("id", ""))] = node


func _resolve_entry_node_id() -> String:
  var entry_node_id := String(story.get("entry_node_id", ""))
  if not entry_node_id.is_empty() and node_map.has(entry_node_id):
    return entry_node_id
  for key in node_map.keys():
    return String(key)
  return ""


func _show_node(node_id: String) -> void:
  if not node_map.has(node_id):
    _set_status("找不到节点：%s" % node_id)
    _show_missing_node(node_id)
    return

  current_node_id = node_id
  var node: Dictionary = node_map[node_id]
  var node_type := String(node.get("type", "dialogue"))
  _stop_auto_timer()
  _stop_fast_forward_timer()
  _stop_text_reveal()
  _clear_choices()
  ending_label.visible = false
  speaker_label.visible = false
  continue_button.visible = false

  match node_type:
    "dialogue":
      speaker_label.visible = true
      speaker_label.text = String(node.get("speaker", "旁白"))
      continue_button.visible = true
      dialogue_next_text = "继续" if not String(node.get("next", "")).is_empty() else "结束预览"
      _start_text_reveal(String(node.get("text", "")), dialogue_next_text)
      _append_history(node_id, speaker_label.text, body_label.text)
      _set_status("正在预览对白节点：%s" % node_id)
    "choice":
      _show_full_text("请选择一个分支。")
      body_label.text = "请选择一个分支。"
      _populate_choices(node.get("options", []))
      _set_auto_play(false)
      _set_fast_forward(false)
      _set_status("正在预览选项节点：%s" % node_id)
    "background":
      _apply_background_node(node)
    "character":
      _apply_character_node(node)
    "bgm":
      _apply_bgm_node(node)
    "end":
      _show_full_text("这个分支已经抵达结尾。")
      ending_label.visible = true
      ending_label.text = String(node.get("title", "未命名结尾"))
      continue_button.visible = true
      continue_button.text = "重新开始"
      _append_history(node_id, "结尾", ending_label.text)
      _set_auto_play(false)
      _set_fast_forward(false)
      _set_status("正在预览结尾节点：%s" % node_id)
    _:
      _show_full_text("暂不支持的节点类型：%s" % node_type)
      continue_button.visible = true
      continue_button.text = "返回起点"
      _set_auto_play(false)
      _set_fast_forward(false)
      _set_status("遇到未支持节点类型：%s" % node_type)
  _refresh_save_slots()


func _populate_choices(options: Variant) -> void:
  if options is not Array or options.is_empty():
    _show_full_text("当前选项节点还没有配置选项。")
    continue_button.visible = true
    continue_button.text = "返回起点"
    _set_auto_play(false)
    _set_fast_forward(false)
    return

  for option in options:
    if option is Dictionary:
      var button := Button.new()
      button.custom_minimum_size = Vector2(0, 52)
      button.text = String(option.get("text", "未命名选项"))
      var next_id := String(option.get("next", ""))
      button.pressed.connect(func() -> void: _jump_to_node(next_id))
      choice_buttons.add_child(button)


func _show_missing_node(node_id: String) -> void:
  speaker_label.visible = false
  ending_label.visible = false
  _show_full_text("当前节点引用了不存在的下一节点：%s" % node_id)
  continue_button.visible = true
  continue_button.text = "返回起点"
  _set_auto_play(false)
  _set_fast_forward(false)
  _clear_choices()


func _start_text_reveal(text: String, next_button_text: String) -> void:
  dialogue_full_text = text
  dialogue_next_text = next_button_text
  body_label.text = dialogue_full_text
  body_label.visible_characters = 0
  is_revealing_text = not dialogue_full_text.is_empty()
  continue_button.text = "显示全文" if is_revealing_text else dialogue_next_text
  if is_revealing_text:
    text_reveal_timer.wait_time = 1.0 / max(text_speed, 1.0)
    text_reveal_timer.start()
  else:
    _finish_text_reveal()


func _finish_text_reveal() -> void:
  _stop_text_reveal()
  body_label.visible_characters = -1
  is_revealing_text = false
  continue_button.text = dialogue_next_text
  _schedule_auto_play_if_possible()
  _schedule_fast_forward_if_possible()


func _show_full_text(text: String) -> void:
  _stop_text_reveal()
  dialogue_full_text = text
  body_label.text = text
  body_label.visible_characters = -1
  is_revealing_text = false


func _on_text_reveal_timeout() -> void:
  if not is_revealing_text:
    return

  body_label.visible_characters += 1
  if body_label.visible_characters >= dialogue_full_text.length():
    _finish_text_reveal()
    return

  text_reveal_timer.wait_time = 1.0 / max(text_speed, 1.0)
  text_reveal_timer.start()


func _stop_text_reveal() -> void:
  if not text_reveal_timer.is_stopped():
    text_reveal_timer.stop()


func _on_dialogue_panel_gui_input(event: InputEvent) -> void:
  if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
    _on_continue_pressed()
    accept_event()


func _unhandled_input(event: InputEvent) -> void:
  if event is InputEventKey and event.pressed and not event.echo:
    if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
      _on_continue_pressed()
      get_viewport().set_input_as_handled()


func _on_continue_pressed() -> void:
  if is_revealing_text:
    _finish_text_reveal()
    return

  if not node_map.has(current_node_id):
    _jump_to_node(_resolve_entry_node_id())
    return

  var node: Dictionary = node_map[current_node_id]
  var node_type := String(node.get("type", "dialogue"))
  match node_type:
    "dialogue":
      var next_id := String(node.get("next", ""))
      if next_id.is_empty():
        _jump_to_node(_resolve_entry_node_id())
      else:
        _jump_to_node(next_id)
    "end":
      _jump_to_node(_resolve_entry_node_id())
    _:
      _jump_to_node(_resolve_entry_node_id())


func _jump_to_node(node_id: String) -> void:
  if node_id.is_empty():
    _set_status("下一节点为空，已回到起点。")
    _show_node(_resolve_entry_node_id())
    return
  _show_node(node_id)


func _apply_background_node(node: Dictionary) -> void:
  var display_name := String(node.get("name", "背景"))
  var path := String(node.get("path", ""))
  visual_state["background"] = display_name
  visual_state["background_path"] = path
  current_background_label.text = "背景：%s" % display_name
  background_image.texture = _load_texture(path)
  _show_full_text("背景切换：%s" % display_name)
  _append_history(String(node.get("id", "")), "背景", display_name)
  _jump_after_resource_node(node)


func _apply_character_node(node: Dictionary) -> void:
  var display_name := String(node.get("name", "角色立绘"))
  var path := String(node.get("path", ""))
  visual_state["character"] = display_name
  visual_state["character_path"] = path
  current_character_label.text = "立绘：%s" % display_name
  character_image.texture = _load_texture(path)
  _show_full_text("立绘切换：%s" % display_name)
  _append_history(String(node.get("id", "")), "立绘", display_name)
  _jump_after_resource_node(node)


func _apply_bgm_node(node: Dictionary) -> void:
  var display_name := String(node.get("name", "BGM"))
  var path := String(node.get("path", ""))
  visual_state["bgm"] = display_name
  visual_state["bgm_path"] = path
  current_bgm_label.text = "BGM：%s" % display_name
  _play_bgm(path)
  _show_full_text("BGM 切换：%s" % display_name)
  _append_history(String(node.get("id", "")), "BGM", display_name)
  _jump_after_resource_node(node)


func _jump_after_resource_node(node: Dictionary) -> void:
  var next_id := String(node.get("next", ""))
  if next_id.is_empty():
    continue_button.visible = true
    continue_button.text = "返回起点"
    _set_auto_play(false)
    _set_fast_forward(false)
    _set_status("资源节点没有配置下一节点。")
    return
  call_deferred("_jump_to_node", next_id)


func _load_texture(path: String) -> Texture2D:
  if path.strip_edges().is_empty():
    return null

  if path.begins_with("res://"):
    var texture := load(path)
    return texture if texture is Texture2D else null

  if not FileAccess.file_exists(path):
    return null

  var image := Image.new()
  if image.load(path) != OK:
    return null
  return ImageTexture.create_from_image(image)


func _load_audio_stream(path: String) -> AudioStream:
  if path.strip_edges().is_empty():
    return null

  if path.begins_with("res://"):
    var resource := load(path)
    return resource if resource is AudioStream else null

  if not FileAccess.file_exists(path):
    return null

  match path.get_extension().to_lower():
    "ogg":
      return AudioStreamOggVorbis.load_from_file(path)
    "mp3":
      return AudioStreamMP3.load_from_file(path)
    "wav":
      return AudioStreamWAV.load_from_file(path)
    _:
      return null


func _play_bgm(path: String) -> void:
  if path.strip_edges().is_empty():
    bgm_player.stop()
    return

  var stream := _load_audio_stream(path)
  if stream == null:
    _set_status("BGM 加载失败，请确认音频格式为 ogg / mp3 / wav。")
    return

  bgm_player.stream = stream
  _apply_bgm_volume()
  bgm_player.play()


func _apply_cover_as_initial_background() -> void:
  var cover_path := String(metadata.get("cover_path", ""))
  if cover_path.is_empty():
    return
  background_image.texture = _load_texture(cover_path)
  visual_state["background"] = "作品封面"
  visual_state["background_path"] = cover_path
  current_background_label.text = "背景：作品封面"


func _save_slot(slot_index: int) -> void:
  if current_node_id.is_empty():
    _set_status("当前没有可保存的进度。")
    return

  var save_data := {
    "project_id": SessionState.preview_project_id,
    "origin": SessionState.preview_origin,
    "node_id": current_node_id,
    "title": String(metadata.get("title", "未命名作品")),
    "summary": _current_node_summary(),
    "history": history_entries.duplicate(true),
    "visual_state": visual_state.duplicate(true),
  }
  if library.save_runtime_slot(_save_kind(), SessionState.preview_project_id, slot_index, save_data):
    _set_status("已保存到存档位 %d。" % slot_index)
    _refresh_save_slots()
  else:
    _set_status("存档失败，请确认当前作品仍在本地库中。")


func _load_slot(slot_index: int) -> void:
  var save_data: Dictionary = library.load_runtime_slot(_save_kind(), SessionState.preview_project_id, slot_index)
  if save_data.is_empty():
    _set_status("存档位 %d 为空。" % slot_index)
    return

  var node_id := String(save_data.get("node_id", ""))
  if node_id.is_empty():
    _set_status("存档位 %d 缺少节点信息。" % slot_index)
    return

  _restore_visual_state(save_data.get("visual_state", {}))
  _show_node(node_id)
  var history_value: Variant = save_data.get("history", [])
  if history_value is Array:
    history_entries = []
    for entry in history_value:
      if entry is Dictionary:
        history_entries.append(entry)
    _refresh_history_list()
  _set_status("已读取存档位 %d。" % slot_index)


func _restore_visual_state(value: Variant) -> void:
  if value is not Dictionary:
    return

  var state: Dictionary = value
  visual_state["background"] = String(state.get("background", ""))
  visual_state["background_path"] = String(state.get("background_path", ""))
  visual_state["character"] = String(state.get("character", ""))
  visual_state["character_path"] = String(state.get("character_path", ""))
  visual_state["bgm"] = String(state.get("bgm", ""))
  visual_state["bgm_path"] = String(state.get("bgm_path", ""))

  current_background_label.text = "背景：%s" % (visual_state["background"] if not String(visual_state["background"]).is_empty() else "未设置")
  current_character_label.text = "立绘：%s" % (visual_state["character"] if not String(visual_state["character"]).is_empty() else "未设置")
  current_bgm_label.text = "BGM：%s" % (visual_state["bgm"] if not String(visual_state["bgm"]).is_empty() else "未设置")
  background_image.texture = _load_texture(String(visual_state["background_path"]))
  character_image.texture = _load_texture(String(visual_state["character_path"]))
  _play_bgm(String(visual_state["bgm_path"]))


func _refresh_save_slots() -> void:
  if SessionState.preview_project_id.is_empty():
    for index in range(SAVE_SLOT_COUNT):
      save_buttons[index].disabled = true
      load_buttons[index].disabled = true
    return

  var slots: Array = library.list_runtime_slots(_save_kind(), SessionState.preview_project_id, SAVE_SLOT_COUNT)
  for index in range(SAVE_SLOT_COUNT):
    var slot: Dictionary = slots[index]
    var slot_index := index + 1
    save_buttons[index].text = "保存 %d" % slot_index
    save_buttons[index].disabled = current_node_id.is_empty()
    if bool(slot.get("exists", false)):
      load_buttons[index].text = "读取 %d · %s" % [slot_index, String(slot.get("summary", "已有存档"))]
      load_buttons[index].disabled = false
    else:
      load_buttons[index].text = "读取 %d · 空" % slot_index
      load_buttons[index].disabled = true


func _current_node_summary() -> String:
  if not node_map.has(current_node_id):
    return current_node_id

  var node: Dictionary = node_map[current_node_id]
  var node_type := String(node.get("type", "dialogue"))
  match node_type:
    "dialogue":
      var text := String(node.get("text", "")).strip_edges()
      if text.length() > 18:
        text = text.substr(0, 18) + "..."
      return "%s：%s" % [String(node.get("speaker", "旁白")), text]
    "choice":
      return "选项分支"
    "background":
      return "背景：%s" % String(node.get("name", "背景"))
    "character":
      return "立绘：%s" % String(node.get("name", "角色立绘"))
    "bgm":
      return "BGM：%s" % String(node.get("name", "BGM"))
    "end":
      return "结尾：%s" % String(node.get("title", "未命名结尾"))
    _:
      return current_node_id


func _save_kind() -> String:
  return KIND_GAME if SessionState.preview_origin == KIND_GAME else KIND_PROJECT


func _append_history(node_id: String, speaker: String, text: String) -> void:
  if text.strip_edges().is_empty():
    return

  if not history_entries.is_empty():
    var last_entry: Dictionary = history_entries[-1]
    if String(last_entry.get("node_id", "")) == node_id and String(last_entry.get("text", "")) == text:
      return

  history_entries.append({
    "node_id": node_id,
    "speaker": speaker,
    "text": text,
  })
  if history_entries.size() > 50:
    history_entries.pop_front()
  _refresh_history_list()


func _refresh_history_list() -> void:
  history_list.clear()
  for entry in history_entries:
    var speaker := String(entry.get("speaker", ""))
    var text := String(entry.get("text", ""))
    history_list.add_item("%s：%s" % [speaker, text] if not speaker.is_empty() else text)
  if history_list.item_count > 0:
    history_list.select(history_list.item_count - 1)


func _toggle_history() -> void:
  history_card.visible = not history_card.visible
  history_button.text = "隐藏历史" if history_card.visible else "历史"


func _toggle_auto_play() -> void:
  _set_auto_play(not auto_play_enabled)
  if auto_play_enabled:
    _set_fast_forward(false)
    _schedule_auto_play_if_possible()


func _set_auto_play(enabled: bool) -> void:
  auto_play_enabled = enabled
  auto_play_button.text = "停止自动" if auto_play_enabled else "自动播放"
  if not auto_play_enabled:
    _stop_auto_timer()


func _schedule_auto_play_if_possible() -> void:
  if not auto_play_enabled:
    return
  if not node_map.has(current_node_id):
    return

  var node: Dictionary = node_map[current_node_id]
  if String(node.get("type", "")) != "dialogue":
    _set_auto_play(false)
    return

  auto_play_timer.wait_time = auto_play_delay
  auto_play_timer.start()


func _stop_auto_timer() -> void:
  if not auto_play_timer.is_stopped():
    auto_play_timer.stop()


func _on_auto_play_timeout() -> void:
  if auto_play_enabled:
    _on_continue_pressed()


func _toggle_fast_forward() -> void:
  _set_fast_forward(not fast_forward_enabled)
  if fast_forward_enabled:
    _set_auto_play(false)
    _schedule_fast_forward_if_possible()


func _set_fast_forward(enabled: bool) -> void:
  fast_forward_enabled = enabled
  fast_forward_button.text = "停止快进" if fast_forward_enabled else "快进"
  if not fast_forward_enabled:
    _stop_fast_forward_timer()


func _schedule_fast_forward_if_possible() -> void:
  if not fast_forward_enabled:
    return
  if not node_map.has(current_node_id):
    return

  var node: Dictionary = node_map[current_node_id]
  if String(node.get("type", "")) != "dialogue":
    _set_fast_forward(false)
    return

  fast_forward_timer.wait_time = fast_forward_delay
  fast_forward_timer.start()


func _stop_fast_forward_timer() -> void:
  if not fast_forward_timer.is_stopped():
    fast_forward_timer.stop()


func _on_fast_forward_timeout() -> void:
  if fast_forward_enabled:
    _on_continue_pressed()


func _toggle_settings() -> void:
  settings_card.visible = not settings_card.visible
  settings_button.text = "隐藏设置" if settings_card.visible else "设置"


func _on_auto_delay_changed(value: float) -> void:
  auto_play_delay = value
  _refresh_settings_labels()
  if auto_play_enabled:
    _schedule_auto_play_if_possible()


func _on_fast_delay_changed(value: float) -> void:
  fast_forward_delay = value
  _refresh_settings_labels()
  if fast_forward_enabled:
    _schedule_fast_forward_if_possible()


func _on_text_speed_changed(value: float) -> void:
  text_speed = value
  _refresh_settings_labels()
  if is_revealing_text:
    text_reveal_timer.wait_time = 1.0 / max(text_speed, 1.0)


func _on_bgm_volume_changed(value: float) -> void:
  bgm_volume = value
  bgm_muted = false
  _apply_bgm_volume()
  _refresh_settings_labels()


func _toggle_bgm_mute() -> void:
  bgm_muted = not bgm_muted
  _apply_bgm_volume()
  _refresh_settings_labels()


func _apply_bgm_volume() -> void:
  var effective_volume := 0.0 if bgm_muted else bgm_volume
  bgm_player.volume_db = -80.0 if effective_volume <= 0.0 else linear_to_db(effective_volume)
  mute_bgm_button.text = "取消静音" if bgm_muted else "静音 BGM"


func _on_show_save_panel_toggled(enabled: bool) -> void:
  save_card.visible = enabled


func _on_show_history_panel_toggled(enabled: bool) -> void:
  history_card.visible = enabled
  history_button.text = "隐藏历史" if history_card.visible else "历史"


func _refresh_settings_labels() -> void:
  auto_delay_value.text = "%.1fs" % auto_play_delay
  fast_delay_value.text = "%.2fs" % fast_forward_delay
  text_speed_value.text = "%d 字/秒" % int(round(text_speed))
  bgm_volume_value.text = "%d%%" % int(round(bgm_volume * 100.0))


func _clear_choices() -> void:
  for child in choice_buttons.get_children():
    child.queue_free()


func _on_back_pressed() -> void:
  if SessionState.preview_origin == "project":
    get_tree().change_scene_to_file(EDITOR_SCENE_PATH)
  else:
    get_tree().change_scene_to_file(TITLE_MENU_SCENE_PATH)


func _set_status(message: String) -> void:
  status_label.text = message
