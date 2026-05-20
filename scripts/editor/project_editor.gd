extends Control

const APP_SCENE_PATH := "res://scenes/app/app.tscn"
const PREVIEW_SCENE_PATH := "res://scenes/runtime/story_preview.tscn"
const EDITOR_BACKDROP_PATH := "res://material/backgrounds/editor/editor_background.png"
const DEFAULT_REFERENCE_PATH := "res://material/characters/neeko/neeko_reference_01.png"
const LibraryServiceRef = preload("res://scripts/core/library_service.gd")

@onready var project_title_value: LineEdit = %ProjectTitleValue
@onready var author_value: LineEdit = %AuthorValue
@onready var version_value: LineEdit = %VersionValue
@onready var description_value: TextEdit = %DescriptionValue
@onready var backdrop: TextureRect = %Backdrop
@onready var cover_preview: TextureRect = %CoverPreview
@onready var cover_path_label: Label = %CoverPathLabel
@onready var reference_preview: TextureRect = %ReferencePreview
@onready var reference_path_label: Label = %ReferencePathLabel
@onready var library_type_value: OptionButton = %LibraryTypeValue
@onready var library_preview: TextureRect = %LibraryPreview
@onready var library_path_label: Label = %LibraryPathLabel
@onready var library_list: ItemList = %LibraryList
@onready var story_graph: GraphEdit = %StoryGraph
@onready var left_collapse_button: Button = %LeftCollapseButton
@onready var right_collapse_button: Button = %RightCollapseButton
@onready var entry_node_value: LineEdit = %EntryNodeValue
@onready var node_list: ItemList = %NodeList
@onready var node_id_value: LineEdit = %NodeIdValue
@onready var node_type_value: OptionButton = %NodeTypeValue
@onready var speaker_value: LineEdit = %SpeakerValue
@onready var dialogue_text_value: TextEdit = %DialogueTextValue
@onready var next_node_value: LineEdit = %NextNodeValue
@onready var end_title_value: LineEdit = %EndTitleValue
@onready var choice_options_value: TextEdit = %ChoiceOptionsValue
@onready var resource_name_value: LineEdit = %ResourceNameValue
@onready var resource_path_value: LineEdit = %ResourcePathValue
@onready var resource_next_node_value: LineEdit = %ResourceNextNodeValue
@onready var asset_list: ItemList = %AssetList
@onready var reference_list: ItemList = %ReferenceList
@onready var import_asset_dialog: FileDialog = %ImportAssetDialog
@onready var cover_dialog: FileDialog = %CoverDialog
@onready var reference_dialog: FileDialog = %ReferenceDialog
@onready var dialogue_group: VBoxContainer = %DialogueGroup
@onready var choice_group: VBoxContainer = %ChoiceGroup
@onready var end_group: VBoxContainer = %EndGroup
@onready var resource_group: VBoxContainer = %ResourceGroup
@onready var status_label: Label = %StatusLabel
@onready var project_label: Label = %ProjectLabel
@onready var export_dialog: FileDialog = %ExportDialog

var library = LibraryServiceRef.new()
var project_id := ""
var metadata: Dictionary = {}
var story: Dictionary = {}
var editor_state: Dictionary = {}
var assets: Dictionary = {}
var selected_index := -1
var pending_export_kind := ""
var pending_asset_type := "background"
var visible_assets: Array = []
var reference_assets: Array = []
var library_assets: Array = []
var left_sidebar_collapsed := false
var right_sidebar_collapsed := false


func _ready() -> void:
  library.setup()
  backdrop.texture = _load_texture_from_path(EDITOR_BACKDROP_PATH)
  node_type_value.add_item("dialogue")
  node_type_value.add_item("choice")
  node_type_value.add_item("end")
  node_type_value.add_item("background")
  node_type_value.add_item("character")
  node_type_value.add_item("bgm")
  %BackButton.pressed.connect(_go_back)
  %SaveButton.pressed.connect(_on_save_pressed)
  %PreviewButton.pressed.connect(_on_preview_pressed)
  %ExportProjectButton.pressed.connect(func() -> void: _begin_export("project"))
  %ExportGameButton.pressed.connect(func() -> void: _begin_export("game"))
  %ImportCoverButton.pressed.connect(_on_import_cover_pressed)
  %ClearCoverButton.pressed.connect(_on_clear_cover_pressed)
  %ImportReferenceButton.pressed.connect(_on_import_reference_pressed)
  %ClearReferenceButton.pressed.connect(_on_clear_reference_pressed)
  %AddDialogueButton.pressed.connect(func() -> void: _on_add_node_pressed("dialogue"))
  %AddChoiceButton.pressed.connect(func() -> void: _on_add_node_pressed("choice"))
  %AddEndButton.pressed.connect(func() -> void: _on_add_node_pressed("end"))
  %AddBackgroundButton.pressed.connect(func() -> void: _on_add_node_pressed("background"))
  %AddCharacterButton.pressed.connect(func() -> void: _on_add_node_pressed("character"))
  %AddBgmButton.pressed.connect(func() -> void: _on_add_node_pressed("bgm"))
  %ImportAssetButton.pressed.connect(_on_import_asset_pressed)
  %ApplyAssetButton.pressed.connect(_on_apply_asset_pressed)
  %DeleteNodeButton.pressed.connect(_on_delete_node_pressed)
  node_list.item_selected.connect(_on_node_selected)
  node_type_value.item_selected.connect(_on_node_type_changed)
  asset_list.item_selected.connect(_on_asset_selected)
  reference_list.item_selected.connect(_on_reference_selected)
  export_dialog.file_selected.connect(_on_export_file_selected)
  import_asset_dialog.file_selected.connect(_on_import_asset_file_selected)
  cover_dialog.file_selected.connect(_on_cover_file_selected)
  reference_dialog.file_selected.connect(_on_reference_file_selected)
  _load_project()


func _load_project() -> void:
  project_id = SessionState.current_project_id
  if project_id.is_empty():
    _go_back()
    return

  var payload: Dictionary = library.load_project(project_id)
  if payload.is_empty():
    _set_status("未能读取当前工程，已返回首页。")
    _go_back()
    return

  metadata = payload.get("metadata", {}).duplicate(true)
  story = payload.get("story", {}).duplicate(true)
  editor_state = payload.get("editor_state", {}).duplicate(true)
  assets = payload.get("assets", {}).duplicate(true)
  _populate_project_form()
  _populate_node_list()
  _refresh_asset_list()
  _refresh_reference_list()
  _refresh_reference_preview()

  var selected_node_id := String(editor_state.get("selected_node_id", ""))
  var index := _find_node_index_by_id(selected_node_id)
  if index < 0 and _nodes().size() > 0:
    index = 0
  if index >= 0:
    _select_node(index)
  else:
    _clear_node_form()
  _set_status("已载入工程，可以开始编辑剧情节点。")


func _populate_project_form() -> void:
  project_label.text = "当前工程：%s" % String(metadata.get("title", "未命名作品"))
  project_title_value.text = String(metadata.get("title", ""))
  author_value.text = String(metadata.get("author", ""))
  version_value.text = String(metadata.get("version", "0.1.0"))
  description_value.text = String(metadata.get("description", ""))
  entry_node_value.text = String(story.get("entry_node_id", "start"))
  _refresh_cover_preview()
  _refresh_reference_preview()


func _populate_node_list() -> void:
  node_list.clear()
  for node in _nodes():
    var node_id := String(node.get("id", "node"))
    var node_type := String(node.get("type", "dialogue"))
    node_list.add_item("%s  ·  %s" % [node_id, node_type])


func _on_node_selected(index: int) -> void:
  _save_selected_node_from_form()
  selected_index = index
  editor_state["selected_node_id"] = _selected_node().get("id", "")
  _populate_node_form(_selected_node())


func _select_node(index: int) -> void:
  selected_index = index
  if not node_list.is_selected(index):
    node_list.select(index)
  editor_state["selected_node_id"] = _selected_node().get("id", "")
  _populate_node_form(_selected_node())


func _populate_node_form(node: Dictionary) -> void:
  if node.is_empty():
    _clear_node_form()
    return

  node_id_value.text = String(node.get("id", ""))
  var node_type := String(node.get("type", "dialogue"))
  _set_type_option(node_type)
  speaker_value.text = String(node.get("speaker", ""))
  dialogue_text_value.text = String(node.get("text", ""))
  next_node_value.text = String(node.get("next", ""))
  end_title_value.text = String(node.get("title", ""))
  choice_options_value.text = _format_choice_options(node.get("options", []))
  resource_name_value.text = String(node.get("name", ""))
  resource_path_value.text = String(node.get("path", ""))
  resource_next_node_value.text = String(node.get("next", ""))
  _update_type_groups(node_type)


func _clear_node_form() -> void:
  node_id_value.text = ""
  speaker_value.text = ""
  dialogue_text_value.text = ""
  next_node_value.text = ""
  end_title_value.text = ""
  choice_options_value.text = ""
  resource_name_value.text = ""
  resource_path_value.text = ""
  resource_next_node_value.text = ""
  _set_type_option("dialogue")
  _update_type_groups("dialogue")


func _on_node_type_changed(index: int) -> void:
  var node_type := node_type_value.get_item_text(index)
  _update_type_groups(node_type)
  _refresh_asset_list()


func _on_add_node_pressed(node_type: String) -> void:
  _save_selected_node_from_form()
  var node_id := _generate_node_id(node_type)
  var node := _build_default_node(node_id, node_type)
  _nodes().append(node)
  _populate_node_list()
  _select_node(_nodes().size() - 1)
  _set_status("已添加节点：%s" % node_id)


func _on_delete_node_pressed() -> void:
  if selected_index < 0 or selected_index >= _nodes().size():
    _set_status("当前没有可删除的节点。")
    return

  var removed_id := String(_selected_node().get("id", ""))
  _nodes().remove_at(selected_index)
  if _nodes().is_empty():
    _nodes().append(_build_default_node("start", "dialogue"))
  if entry_node_value.text == removed_id:
    entry_node_value.text = String(_nodes()[0].get("id", "start"))
  _populate_node_list()
  _select_node(clamp(selected_index, 0, _nodes().size() - 1))
  _set_status("已删除节点：%s" % removed_id)


func _on_save_pressed() -> void:
  if _save_project_data():
    project_label.text = "当前工程：%s" % String(metadata.get("title", "未命名作品"))
    _populate_node_list()
    _set_status("工程已保存。")
  else:
    _set_status("保存失败，请检查工程目录是否仍然存在。")


func _on_preview_pressed() -> void:
  if not _save_project_data():
    _set_status("试玩前保存失败，请先检查工程状态。")
    return

  SessionState.open_preview(project_id, metadata, story, editor_state, "project")
  get_tree().change_scene_to_file(PREVIEW_SCENE_PATH)


func _begin_export(kind: String) -> void:
  if not _save_project_data():
    _set_status("导出前保存失败，请先检查工程状态。")
    return

  pending_export_kind = kind
  var title := _safe_filename(String(metadata.get("title", "untitled")))
  export_dialog.current_file = "%s.%s" % [title, "gala-project" if kind == "project" else "gala-game"]
  export_dialog.title = "导出%s" % ("制作版工程包" if kind == "project" else "分享版作品包")
  export_dialog.popup_centered_ratio(0.72)


func _on_export_file_selected(path: String) -> void:
  if pending_export_kind.is_empty():
    return

  var payload: Dictionary = library.build_project_package(metadata, story, editor_state, assets) if pending_export_kind == "project" else library.build_game_package(metadata, story, assets)
  if library.write_package_archive(path, payload):
    _set_status("导出完成：%s" % path.get_file())
  else:
    _set_status("导出失败：无法写入目标文件。")
  pending_export_kind = ""


func _save_selected_node_from_form() -> void:
  if selected_index < 0 or selected_index >= _nodes().size():
    return

  var node_type := node_type_value.get_item_text(node_type_value.selected)
  var node := _selected_node().duplicate(true)
  node["id"] = node_id_value.text.strip_edges()
  node["type"] = node_type
  node.erase("speaker")
  node.erase("text")
  node.erase("next")
  node.erase("title")
  node.erase("options")
  node.erase("name")
  node.erase("path")

  match node_type:
    "dialogue":
      node["speaker"] = speaker_value.text.strip_edges()
      node["text"] = dialogue_text_value.text.strip_edges()
      node["next"] = next_node_value.text.strip_edges()
    "choice":
      node["options"] = _parse_choice_options(choice_options_value.text)
    "end":
      node["title"] = end_title_value.text.strip_edges()
    "background", "character", "bgm":
      node["name"] = resource_name_value.text.strip_edges()
      node["path"] = resource_path_value.text.strip_edges()
      node["next"] = resource_next_node_value.text.strip_edges()

  _nodes()[selected_index] = node
  _populate_node_list()
  _restore_selection_after_refresh()


func _restore_selection_after_refresh() -> void:
  if selected_index < 0 or selected_index >= _nodes().size():
    return
  node_list.select(selected_index)


func _selected_node() -> Dictionary:
  if selected_index < 0 or selected_index >= _nodes().size():
    return {}
  return _nodes()[selected_index]


func _nodes() -> Array:
  if not story.has("nodes"):
    story["nodes"] = []
  return story["nodes"]


func _set_type_option(node_type: String) -> void:
  for index in range(node_type_value.item_count):
    if node_type_value.get_item_text(index) == node_type:
      node_type_value.select(index)
      return
  node_type_value.select(0)


func _update_type_groups(node_type: String) -> void:
  dialogue_group.visible = node_type == "dialogue"
  choice_group.visible = node_type == "choice"
  end_group.visible = node_type == "end"
  resource_group.visible = node_type in ["background", "character", "bgm"]


func _find_node_index_by_id(node_id: String) -> int:
  for index in range(_nodes().size()):
    if String(_nodes()[index].get("id", "")) == node_id:
      return index
  return -1


func _generate_node_id(node_type: String) -> String:
  var prefix := "node"
  match node_type:
    "dialogue":
      prefix = "dialogue"
    "choice":
      prefix = "choice"
    "end":
      prefix = "end"
    "background":
      prefix = "bg"
    "character":
      prefix = "char"
    "bgm":
      prefix = "bgm"

  var index := _nodes().size() + 1
  var candidate := "%s_%d" % [prefix, index]
  while _find_node_index_by_id(candidate) >= 0:
    index += 1
    candidate = "%s_%d" % [prefix, index]
  return candidate


func _build_default_node(node_id: String, node_type: String) -> Dictionary:
  match node_type:
    "choice":
      return {
        "id": node_id,
        "type": "choice",
        "options": [
          {"text": "选项一", "next": "end_1"},
          {"text": "选项二", "next": "end_2"}
        ]
      }
    "end":
      return {
        "id": node_id,
        "type": "end",
        "title": "新的结尾"
      }
    "background":
      return {
        "id": node_id,
        "type": "background",
        "name": "背景",
        "path": "",
        "next": ""
      }
    "character":
      return {
        "id": node_id,
        "type": "character",
        "name": "角色立绘",
        "path": "",
        "next": ""
      }
    "bgm":
      return {
        "id": node_id,
        "type": "bgm",
        "name": "BGM",
        "path": "",
        "next": ""
      }
    _:
      return {
        "id": node_id,
        "type": "dialogue",
        "speaker": "角色",
        "text": "请输入这句对白。",
        "next": ""
      }


func _format_choice_options(options: Variant) -> String:
  if options is not Array:
    return ""

  var lines: Array[String] = []
  for option in options:
    if option is Dictionary:
      lines.append("%s => %s" % [String(option.get("text", "")), String(option.get("next", ""))])
  return "\n".join(lines)


func _parse_choice_options(text: String) -> Array:
  var options: Array = []
  for raw_line in text.split("\n"):
    var line := raw_line.strip_edges()
    if line.is_empty():
      continue
    var parts := line.split("=>", false, 1)
    if parts.size() == 2:
      options.append({
        "text": parts[0].strip_edges(),
        "next": parts[1].strip_edges()
      })
    else:
      options.append({
        "text": line,
        "next": ""
      })
  return options


func _go_back() -> void:
  SessionState.clear_preview()
  SessionState.clear_project()
  get_tree().change_scene_to_file(APP_SCENE_PATH)


func _set_status(message: String) -> void:
  status_label.text = message


func _save_project_data() -> bool:
  _save_selected_node_from_form()
  metadata["title"] = project_title_value.text.strip_edges()
  metadata["author"] = author_value.text.strip_edges()
  metadata["version"] = version_value.text.strip_edges()
  metadata["description"] = description_value.text.strip_edges()
  if not metadata.has("cover_path"):
    metadata["cover_path"] = ""
  if not metadata.has("reference_asset_id"):
    metadata["reference_asset_id"] = ""
  story["entry_node_id"] = entry_node_value.text.strip_edges()
  if String(story.get("entry_node_id", "")).is_empty() and _nodes().size() > 0:
    story["entry_node_id"] = String(_nodes()[0].get("id", "start"))
    entry_node_value.text = story["entry_node_id"]

  editor_state["selected_node_id"] = _selected_node().get("id", "") if selected_index >= 0 else ""
  return library.save_project(project_id, metadata, story, editor_state, assets)


func _safe_filename(text: String) -> String:
  var value := text.strip_edges()
  if value.is_empty():
    value = "untitled"
  for invalid in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
    value = value.replace(invalid, "_")
  return value


func _on_import_asset_pressed() -> void:
  pending_asset_type = _asset_type_for_current_node()
  import_asset_dialog.title = "导入%s素材" % _asset_type_label(pending_asset_type)
  import_asset_dialog.popup_centered_ratio(0.72)


func _on_import_asset_file_selected(path: String) -> void:
  var result: Dictionary = library.import_project_asset(project_id, path, pending_asset_type)
  if not result.get("ok", false):
    _set_status("素材导入失败：%s" % result.get("error", "未知错误"))
    return

  assets = library.load_project(project_id).get("assets", {}).duplicate(true)
  _refresh_asset_list()
  var asset: Dictionary = result.get("asset", {})
  _apply_asset_to_form(asset)
  _set_status("已导入素材：%s" % asset.get("name", "未命名素材"))


func _on_apply_asset_pressed() -> void:
  var selected := asset_list.get_selected_items()
  if selected.is_empty():
    _set_status("请先在资源库里选中一个素材。")
    return
  _apply_asset_to_form(visible_assets[selected[0]])


func _on_asset_selected(index: int) -> void:
  if index >= 0 and index < visible_assets.size():
    _apply_asset_to_form(visible_assets[index])


func _refresh_asset_list() -> void:
  asset_list.clear()
  visible_assets = _assets_for_type(_asset_type_for_current_node())
  for asset in visible_assets:
    asset_list.add_item("%s  ·  %s" % [String(asset.get("name", "未命名素材")), String(asset.get("source_file", ""))])


func _refresh_reference_list() -> void:
  reference_list.clear()
  reference_assets = _assets_for_type("reference")
  for asset in reference_assets:
    reference_list.add_item("%s  ·  %s" % [String(asset.get("name", "未命名参考图")), String(asset.get("source_file", ""))])

  var active_reference_id := String(metadata.get("reference_asset_id", ""))
  if not active_reference_id.is_empty():
    var active_index := _find_asset_index_by_id(reference_assets, active_reference_id)
    if active_index >= 0:
      reference_list.select(active_index)


func _apply_asset_to_form(asset: Dictionary) -> void:
  resource_name_value.text = String(asset.get("name", ""))
  resource_path_value.text = String(asset.get("path", ""))


func _asset_type_for_current_node() -> String:
  var node_type := node_type_value.get_item_text(node_type_value.selected)
  if node_type in ["background", "character", "bgm"]:
    return node_type
  return "background"


func _assets_for_type(asset_type: String) -> Array:
  match asset_type:
    "background":
      return assets.get("backgrounds", [])
    "character":
      return assets.get("characters", [])
    "reference":
      return assets.get("references", [])
    "bgm":
      return assets.get("audio", [])
    _:
      return []


func _asset_type_label(asset_type: String) -> String:
  match asset_type:
    "background":
      return "背景"
    "character":
      return "立绘"
    "reference":
      return "参考图"
    "bgm":
      return "BGM"
    _:
      return "资源"


func _on_import_cover_pressed() -> void:
  cover_dialog.popup_centered_ratio(0.72)


func _on_cover_file_selected(path: String) -> void:
  var result: Dictionary = library.import_project_cover(project_id, path)
  if not result.get("ok", false):
    _set_status("封面导入失败：%s" % result.get("error", "未知错误"))
    return

  metadata["cover_path"] = String(result.get("path", ""))
  _refresh_cover_preview()
  _save_project_data()
  _set_status("已设置作品封面：%s" % path.get_file())


func _on_clear_cover_pressed() -> void:
  metadata["cover_path"] = ""
  _refresh_cover_preview()
  _save_project_data()
  _set_status("已清除作品封面。")


func _on_import_reference_pressed() -> void:
  reference_dialog.popup_centered_ratio(0.72)


func _on_reference_file_selected(path: String) -> void:
  var result: Dictionary = library.import_project_asset(project_id, path, "reference")
  if not result.get("ok", false):
    _set_status("参考图导入失败：%s" % result.get("error", "未知错误"))
    return

  assets = library.load_project(project_id).get("assets", {}).duplicate(true)
  _refresh_reference_list()
  _apply_reference_asset(result.get("asset", {}))
  _set_status("已导入参考图：%s" % path.get_file())


func _on_clear_reference_pressed() -> void:
  metadata["reference_asset_id"] = ""
  _refresh_reference_preview()
  _save_project_data()
  _set_status("已清除参考图。")


func _on_reference_selected(index: int) -> void:
  if index >= 0 and index < reference_assets.size():
    _apply_reference_asset(reference_assets[index])


func _apply_reference_asset(asset: Dictionary) -> void:
  if asset.is_empty():
    metadata["reference_asset_id"] = ""
    _refresh_reference_preview()
    return

  metadata["reference_asset_id"] = String(asset.get("id", ""))
  _refresh_reference_preview()
  _save_project_data()


func _find_asset_index_by_id(asset_entries: Array, asset_id: String) -> int:
  for index in range(asset_entries.size()):
    if String(asset_entries[index].get("id", "")) == asset_id:
      return index
  return -1


func _refresh_cover_preview() -> void:
  var cover_path := String(metadata.get("cover_path", ""))
  cover_path_label.text = "当前封面：%s" % (cover_path.get_file() if not cover_path.is_empty() else "未设置")
  cover_preview.texture = _load_texture_from_path(cover_path)


func _reference_path_from_metadata() -> String:
  var reference_id := String(metadata.get("reference_asset_id", ""))
  if not reference_id.is_empty():
    for asset in reference_assets:
      if String(asset.get("id", "")) == reference_id:
        return String(asset.get("path", ""))

  if FileAccess.file_exists(DEFAULT_REFERENCE_PATH):
    return DEFAULT_REFERENCE_PATH
  return ""


func _refresh_reference_preview() -> void:
  var reference_path := _reference_path_from_metadata()
  if reference_path.is_empty():
    reference_path_label.text = "当前参考图：未设置"
  elif String(metadata.get("reference_asset_id", "")).is_empty():
    reference_path_label.text = "当前参考图：%s（默认参考）" % reference_path.get_file()
  else:
    reference_path_label.text = "当前参考图：%s" % reference_path.get_file()
  reference_preview.texture = _load_texture_from_path(reference_path)


func _load_texture_from_path(path: String) -> Texture2D:
  if path.is_empty() or not FileAccess.file_exists(path):
    return null
  var image := Image.new()
  if image.load(path) != OK:
    return null
  return ImageTexture.create_from_image(image)
