extends Control

const APP_SCENE_PATH := "res://scenes/app/app.tscn"
const PREVIEW_SCENE_PATH := "res://scenes/runtime/story_preview.tscn"
const EDITOR_BACKDROP_PATH := "res://material/backgrounds/editor/editor_background.png"
const LibraryServiceRef = preload("res://scripts/core/library_service.gd")

const LEFT_SIDEBAR_EXPANDED_WIDTH := 286.0
const LEFT_SIDEBAR_COLLAPSED_WIDTH := 32.0
const RIGHT_PANEL_EXPANDED_WIDTH := 340.0
const RIGHT_PANEL_COLLAPSED_WIDTH := 32.0
const SIDEBAR_TWEEN_DURATION := 0.18
const HEADER_EXPANDED_HEIGHT := 76.0
const HEADER_COLLAPSED_HEIGHT := 32.0
const HEADER_TWEEN_DURATION := 0.16

const GRAPH_MENU_ADD_DIALOGUE := 0
const GRAPH_MENU_ADD_CHOICE := 1
const GRAPH_MENU_ADD_END := 2
const GRAPH_MENU_ADD_BACKGROUND := 3
const GRAPH_MENU_ADD_CHARACTER := 4
const GRAPH_MENU_ADD_BGM := 5
const GRAPH_MENU_DELETE := 6

const ASSET_CONTEXT_APPLY := 0
const ASSET_CONTEXT_DELETE := 1

const NODE_TYPES := ["dialogue", "choice", "end", "background", "character", "bgm"]
const LIBRARY_ASSET_TYPES := [
  {"id": "background", "label": "背景"},
  {"id": "character", "label": "角色图片"},
  {"id": "expression", "label": "表情差分"},
  {"id": "cg", "label": "CG"},
  {"id": "bgm", "label": "BGM"},
  {"id": "voice", "label": "角色语音"},
  {"id": "sfx", "label": "音效"},
  {"id": "ui", "label": "UI素材"},
  {"id": "video", "label": "视频"},
  {"id": "reference", "label": "参考图"},
]

@onready var backdrop: TextureRect = %Backdrop
@onready var header_card: PanelContainer = %HeaderCard
@onready var header_collapsed_row: HBoxContainer = %HeaderCollapsedRow
@onready var header_padding: MarginContainer = $Shell/RootColumn/HeaderCard/HeaderPadding
@onready var header_collapse_button: Button = %HeaderCollapseButton
@onready var header_expand_button: Button = %HeaderExpandButton
@onready var back_button: Button = %BackButton
@onready var save_button: Button = %SaveButton
@onready var preview_button: Button = %PreviewButton
@onready var export_project_button: Button = %ExportProjectButton
@onready var export_game_button: Button = %ExportGameButton
@onready var body_split: HSplitContainer = %BodySplit
@onready var node_card: PanelContainer = %NodeCard
@onready var left_collapsed_card: PanelContainer = %LeftCollapsedCard
@onready var left_expand_button: Button = %LeftExpandButton
@onready var node_scroll: ScrollContainer = $Shell/RootColumn/BodySplit/NodeCard/NodeScroll
@onready var left_collapse_button: Button = %LeftCollapseButton
@onready var node_title_label: Label = %NodeTitle
@onready var node_hint_label: Label = %NodeHint
@onready var library_header: HBoxContainer = $Shell/RootColumn/BodySplit/NodeCard/NodeScroll/NodePadding/NodeColumn/LibraryHeader
@onready var library_import_button: Button = %LibraryImportButton
@onready var library_delete_button: Button = %LibraryDeleteButton
@onready var library_list: ItemList = %LibraryList
@onready var meta_card: PanelContainer = %MetaCard
@onready var right_collapsed_card: PanelContainer = %RightCollapsedCard
@onready var right_expand_button: Button = %RightExpandButton
@onready var meta_scroll: ScrollContainer = $Shell/RootColumn/BodySplit/EditorArea/EditorTopRow/MetaCard/MetaScroll
@onready var right_collapse_button: Button = %RightCollapseButton
@onready var meta_title_label: Label = %MetaTitle
@onready var node_id_label: Label = %NodeIdLabel
@onready var node_id_value: LineEdit = %NodeIdValue
@onready var node_type_label: Label = %NodeTypeLabel
@onready var node_type_value: OptionButton = %NodeTypeValue
@onready var node_name_label: Label = %NodeNameLabel
@onready var node_name_value: LineEdit = %NodeNameValue
@onready var speaker_value: LineEdit = %SpeakerValue
@onready var dialogue_text_value: TextEdit = %DialogueTextValue
@onready var next_node_value: LineEdit = %NextNodeValue
@onready var end_title_value: LineEdit = %EndTitleValue
@onready var choice_options_value: TextEdit = %ChoiceOptionsValue
@onready var resource_name_value: LineEdit = %ResourceNameValue
@onready var resource_path_value: LineEdit = %ResourcePathValue
@onready var resource_next_node_value: LineEdit = %ResourceNextNodeValue
@onready var dialogue_group: VBoxContainer = %DialogueGroup
@onready var choice_group: VBoxContainer = %ChoiceGroup
@onready var end_group: VBoxContainer = %EndGroup
@onready var resource_group: VBoxContainer = %ResourceGroup
@onready var import_asset_button: Button = %ImportAssetButton
@onready var apply_asset_button: Button = %ApplyAssetButton
@onready var asset_list: ItemList = %AssetList
@onready var node_editor_card: PanelContainer = %NodeEditorCard
@onready var node_editor_collapsed_card: PanelContainer = %NodeEditorCollapsedCard
@onready var node_editor_collapse_button: Button = %NodeEditorCollapseButton
@onready var node_editor_expand_button: Button = %NodeEditorExpandButton
@onready var editor_area: VBoxContainer = $Shell/RootColumn/BodySplit/EditorArea
@onready var story_graph: GraphEdit = %StoryGraph
@onready var status_label: Label = %StatusLabel
@onready var export_dialog: FileDialog = %ExportDialog
@onready var import_asset_dialog: FileDialog = %ImportAssetDialog
@onready var asset_context_menu: PopupMenu = %AssetContextMenu
@onready var import_type_menu: PopupMenu = %ImportTypeMenu
@onready var node_graph_menu: PopupMenu = %NodeGraphMenu

var library = LibraryServiceRef.new()
var project_id := ""
var metadata: Dictionary = {}
var story: Dictionary = {}
var editor_state: Dictionary = {}
var assets: Dictionary = {}
var selected_index := -1
var pending_export_kind := ""
var pending_asset_type := "background"
var pending_import_target := "node"
var visible_assets: Array = []
var library_assets: Array = []
var context_asset_id := ""
var library_selected_asset_id := ""
var left_sidebar_collapsed := false
var right_panel_collapsed := false
var header_collapsed := false
var node_editor_collapsed := false
var graph_context_node_id := ""
var graph_context_position := Vector2.ZERO
var suppress_form_events := false


func _ready() -> void:
  library.setup()
  backdrop.texture = _load_texture_from_path(EDITOR_BACKDROP_PATH)
  _setup_static_text()
  _setup_node_type_options()
  _setup_asset_context_menu()
  _setup_import_type_menu()
  _setup_graph_context_menu()
  _connect_signals()
  _load_project()
  _apply_header_state(false)
  _apply_left_sidebar_state(false)
  _apply_right_panel_state(false)
  _apply_node_editor_state(false)
  _update_overlay_positions()


func _setup_static_text() -> void:
  back_button.text = "返回首页"
  save_button.text = "保存工程"
  preview_button.text = "试玩"
  export_project_button.text = "导出制作包"
  export_game_button.text = "导出分享包"
  header_collapse_button.text = "^"
  header_expand_button.text = "v"
  node_title_label.text = "工程素材"
  node_hint_label.text = "把素材拖到下方节点画布，也可以先在这里统一管理。"
  library_import_button.text = "导入"
  library_delete_button.text = "删除"
  meta_title_label.text = "节点信息"
  node_id_label.text = "节点编号"
  node_type_label.text = "节点类型"
  node_name_label.text = "节点名称"


func _connect_signals() -> void:
  back_button.pressed.connect(_go_back)
  save_button.pressed.connect(_on_save_pressed)
  preview_button.pressed.connect(_on_preview_pressed)
  export_project_button.pressed.connect(func() -> void: _begin_export("project"))
  export_game_button.pressed.connect(func() -> void: _begin_export("game"))
  header_collapse_button.pressed.connect(_toggle_header)
  header_expand_button.pressed.connect(_toggle_header)
  left_collapse_button.pressed.connect(_toggle_left_sidebar)
  left_expand_button.pressed.connect(_toggle_left_sidebar)
  right_collapse_button.pressed.connect(_toggle_right_panel)
  right_expand_button.pressed.connect(_toggle_right_panel)
  node_editor_collapse_button.pressed.connect(_toggle_node_editor)
  node_editor_expand_button.pressed.connect(_toggle_node_editor)
  node_type_value.item_selected.connect(_on_node_type_changed)
  node_id_value.text_submitted.connect(func(_text: String) -> void: _apply_form_changes())
  node_name_value.text_changed.connect(func(_text: String) -> void: _apply_form_changes())
  speaker_value.text_changed.connect(func(_text: String) -> void: _apply_form_changes())
  dialogue_text_value.text_changed.connect(_apply_form_changes)
  next_node_value.text_changed.connect(func(_text: String) -> void: _apply_form_changes())
  end_title_value.text_changed.connect(func(_text: String) -> void: _apply_form_changes())
  choice_options_value.text_changed.connect(_apply_form_changes)
  resource_name_value.text_changed.connect(func(_text: String) -> void: _apply_form_changes())
  resource_path_value.text_changed.connect(func(_text: String) -> void: _apply_form_changes())
  resource_next_node_value.text_changed.connect(func(_text: String) -> void: _apply_form_changes())
  library_import_button.pressed.connect(_on_library_import_pressed)
  library_delete_button.pressed.connect(_on_library_delete_pressed)
  library_list.item_selected.connect(_on_library_item_selected)
  library_list.item_activated.connect(_on_library_item_activated)
  if library_list.has_signal("asset_context_requested"):
    library_list.connect("asset_context_requested", _on_library_context_requested)
  if story_graph.has_signal("story_node_selected"):
    story_graph.connect("story_node_selected", _on_story_graph_node_selected)
  if story_graph.has_signal("graph_context_requested"):
    story_graph.connect("graph_context_requested", _on_story_graph_context_requested)
  if story_graph.has_signal("request_add_asset"):
    story_graph.connect("request_add_asset", _on_story_graph_asset_dropped)
  asset_list.item_selected.connect(_on_asset_selected)
  asset_list.item_activated.connect(_on_asset_selected)
  import_asset_button.pressed.connect(_on_node_import_asset_pressed)
  apply_asset_button.pressed.connect(_on_apply_asset_pressed)
  export_dialog.file_selected.connect(_on_export_file_selected)
  import_asset_dialog.file_selected.connect(_on_import_asset_file_selected)
  asset_context_menu.id_pressed.connect(_on_asset_context_menu_id_pressed)
  import_type_menu.id_pressed.connect(_on_import_type_menu_id_pressed)
  node_graph_menu.id_pressed.connect(_on_node_graph_menu_id_pressed)


func _setup_node_type_options() -> void:
  node_type_value.clear()
  for item in NODE_TYPES:
    node_type_value.add_item(item)


func _setup_asset_context_menu() -> void:
  asset_context_menu.clear()
  asset_context_menu.add_item("填入当前节点", ASSET_CONTEXT_APPLY)
  asset_context_menu.add_separator()
  asset_context_menu.add_item("删除素材", ASSET_CONTEXT_DELETE)


func _setup_import_type_menu() -> void:
  import_type_menu.clear()
  for index in range(LIBRARY_ASSET_TYPES.size()):
    var asset_type: Dictionary = LIBRARY_ASSET_TYPES[index]
    import_type_menu.add_item("导入" + String(asset_type.get("label", "")), index)


func _setup_graph_context_menu() -> void:
  node_graph_menu.clear()
  node_graph_menu.add_item("添加对白节点", GRAPH_MENU_ADD_DIALOGUE)
  node_graph_menu.add_item("添加选项节点", GRAPH_MENU_ADD_CHOICE)
  node_graph_menu.add_item("添加结尾节点", GRAPH_MENU_ADD_END)
  node_graph_menu.add_separator()
  node_graph_menu.add_item("添加背景节点", GRAPH_MENU_ADD_BACKGROUND)
  node_graph_menu.add_item("添加角色节点", GRAPH_MENU_ADD_CHARACTER)
  node_graph_menu.add_item("添加 BGM 节点", GRAPH_MENU_ADD_BGM)
  node_graph_menu.add_separator()
  node_graph_menu.add_item("删除当前节点", GRAPH_MENU_DELETE)


func _load_project() -> void:
  project_id = SessionState.current_project_id
  if project_id.is_empty():
    _go_back()
    return

  var payload: Dictionary = library.load_project(project_id)
  if payload.is_empty():
    _set_status("未能读取当前工程")
    _go_back()
    return

  metadata = payload.get("metadata", {}).duplicate(true)
  story = payload.get("story", {}).duplicate(true)
  editor_state = payload.get("editor_state", {}).duplicate(true)
  assets = payload.get("assets", {}).duplicate(true)
  _ensure_story_defaults()
  _ensure_editor_state_defaults()

  _refresh_library_assets()
  _populate_node_graph()

  var selected_node_id := String(editor_state.get("selected_node_id", ""))
  var index := _find_node_index_by_id(selected_node_id)
  if index < 0 and _nodes().size() > 0:
    index = 0
  if index >= 0:
    _select_node(index)
  else:
    _clear_node_form()

  _set_status("工程已加载")


func _ensure_story_defaults() -> void:
  if not story.has("entry_node_id"):
    story["entry_node_id"] = "start"
  if not story.has("nodes") or story.get("nodes") is not Array:
    story["nodes"] = []
  if _nodes().is_empty():
    story["nodes"] = [
      {"id": "start", "type": "dialogue", "speaker": "旁白", "text": "请输入第一句对白。", "next": "end"},
      {"id": "end", "type": "end", "title": "结尾"}
    ]
  if String(story.get("entry_node_id", "")).is_empty():
    story["entry_node_id"] = String(_nodes()[0].get("id", "start"))


func _ensure_editor_state_defaults() -> void:
  if not editor_state.has("selected_node_id"):
    editor_state["selected_node_id"] = String(story.get("entry_node_id", "start"))
  if not editor_state.has("node_positions") or editor_state.get("node_positions") is not Dictionary:
    editor_state["node_positions"] = {}


func _populate_node_graph() -> void:
  if story_graph.has_method("set_graph_data"):
    story_graph.call("set_graph_data", _nodes(), editor_state.get("node_positions", {}), String(editor_state.get("selected_node_id", "")))


func _populate_node_form(node: Dictionary) -> void:
  suppress_form_events = true
  if node.is_empty():
    _clear_node_form()
    suppress_form_events = false
    return

  var node_type := String(node.get("type", "dialogue"))
  node_id_value.text = String(node.get("id", ""))
  _set_type_option(node_type)
  node_name_value.text = _node_name_for_form(node)
  speaker_value.text = String(node.get("speaker", ""))
  dialogue_text_value.text = String(node.get("text", ""))
  next_node_value.text = String(node.get("next", ""))
  end_title_value.text = String(node.get("title", ""))
  choice_options_value.text = _format_choice_options(node.get("options", []))
  resource_name_value.text = String(node.get("name", ""))
  resource_path_value.text = String(node.get("path", ""))
  resource_next_node_value.text = String(node.get("next", ""))
  _update_type_groups(node_type)
  _refresh_asset_list()
  suppress_form_events = false


func _node_name_for_form(node: Dictionary) -> String:
  match String(node.get("type", "dialogue")):
    "dialogue":
      return String(node.get("speaker", ""))
    "choice":
      return "选择节点"
    "end":
      return String(node.get("title", "结尾"))
    _:
      return String(node.get("name", ""))


func _clear_node_form() -> void:
  node_id_value.text = ""
  node_name_value.text = ""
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


func _on_story_graph_node_selected(node_id: String) -> void:
  var index := _find_node_index_by_id(node_id)
  if index >= 0:
    _apply_form_changes()
    _select_node(index)


func _on_story_graph_context_requested(screen_position: Vector2, graph_position: Vector2, node_id: String) -> void:
  graph_context_node_id = node_id
  graph_context_position = graph_position
  node_graph_menu.set_item_disabled(node_graph_menu.get_item_index(GRAPH_MENU_DELETE), node_id.is_empty())
  node_graph_menu.position = Vector2i(screen_position)
  node_graph_menu.popup()


func _on_node_graph_menu_id_pressed(action_id: int) -> void:
  match action_id:
    GRAPH_MENU_ADD_DIALOGUE:
      _create_graph_node("dialogue")
    GRAPH_MENU_ADD_CHOICE:
      _create_graph_node("choice")
    GRAPH_MENU_ADD_END:
      _create_graph_node("end")
    GRAPH_MENU_ADD_BACKGROUND:
      _create_graph_node("background")
    GRAPH_MENU_ADD_CHARACTER:
      _create_graph_node("character")
    GRAPH_MENU_ADD_BGM:
      _create_graph_node("bgm")
    GRAPH_MENU_DELETE:
      if not graph_context_node_id.is_empty():
        var index := _find_node_index_by_id(graph_context_node_id)
        if index >= 0:
          selected_index = index
          _on_delete_node_pressed()


func _create_graph_node(node_type: String) -> void:
  _apply_form_changes()
  var node_id := _generate_node_id(node_type)
  var node := _build_default_node(node_id, node_type)
  _nodes().append(node)
  var positions: Dictionary = editor_state.get("node_positions", {})
  positions[node_id] = graph_context_position
  editor_state["node_positions"] = positions
  _populate_node_graph()
  _select_node(_nodes().size() - 1)
  _set_status("已添加节点：%s" % node_id)


func _select_node(index: int) -> void:
  selected_index = index
  editor_state["selected_node_id"] = String(_selected_node().get("id", ""))
  _populate_node_form(_selected_node())
  _populate_node_graph()


func _selected_node() -> Dictionary:
  if selected_index < 0 or selected_index >= _nodes().size():
    return {}
  return _nodes()[selected_index]


func _nodes() -> Array:
  if not story.has("nodes"):
    story["nodes"] = []
  return story["nodes"]


func _find_node_index_by_id(node_id: String) -> int:
  for index in range(_nodes().size()):
    if String(_nodes()[index].get("id", "")) == node_id:
      return index
  return -1


func _selected_node_type() -> String:
  if node_type_value.selected < 0:
    return "dialogue"
  return node_type_value.get_item_text(node_type_value.selected)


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
  node_name_value.editable = node_type in ["background", "character", "bgm"]


func _on_node_type_changed(index: int) -> void:
  _update_type_groups(node_type_value.get_item_text(index))
  _refresh_asset_list()
  _apply_form_changes()


func _apply_form_changes() -> void:
  if suppress_form_events:
    return
  _save_selected_node_from_form()


func _save_selected_node_from_form() -> void:
  if selected_index < 0 or selected_index >= _nodes().size():
    return

  suppress_form_events = true
  var previous_node := _selected_node().duplicate(true)
  var previous_id := String(previous_node.get("id", ""))
  var node_type := _selected_node_type()
  var node := previous_node
  var node_id := node_id_value.text.strip_edges()
  if node_id.is_empty():
    node_id = previous_id
  if node_id.is_empty():
    node_id = _generate_node_id(node_type)

  node["id"] = node_id
  node["type"] = node_type
  for key in ["speaker", "text", "next", "title", "options", "name", "path"]:
    node.erase(key)

  match node_type:
    "dialogue":
      node["speaker"] = node_name_value.text.strip_edges() if speaker_value.text.strip_edges().is_empty() else speaker_value.text.strip_edges()
      node["text"] = dialogue_text_value.text.strip_edges()
      node["next"] = next_node_value.text.strip_edges()
    "choice":
      node["options"] = _parse_choice_options(choice_options_value.text)
    "end":
      node["title"] = end_title_value.text.strip_edges()
    "background", "character", "bgm":
      node["name"] = node_name_value.text.strip_edges() if not node_name_value.text.strip_edges().is_empty() else resource_name_value.text.strip_edges()
      node["path"] = resource_path_value.text.strip_edges()
      node["next"] = resource_next_node_value.text.strip_edges()

  if node_type == "dialogue" and speaker_value.text.strip_edges().is_empty():
    node["speaker"] = node_name_value.text.strip_edges()
  elif node_type == "dialogue":
    node_name_value.text = speaker_value.text.strip_edges()
  elif node_type == "end":
    node_name_value.text = node["title"]
  elif node_type == "choice":
    node_name_value.text = "选择节点"
  elif node_type in ["background", "character", "bgm"]:
    resource_name_value.text = String(node.get("name", ""))

  _nodes()[selected_index] = node
  editor_state["selected_node_id"] = node_id

  if previous_id != node_id:
    _rename_node_references(previous_id, node_id)

  _populate_node_graph()
  suppress_form_events = false


func _rename_node_references(previous_id: String, new_id: String) -> void:
  if previous_id.is_empty() or previous_id == new_id:
    return

  if String(story.get("entry_node_id", "")) == previous_id:
    story["entry_node_id"] = new_id

  var positions: Dictionary = editor_state.get("node_positions", {})
  if positions.has(previous_id):
    positions[new_id] = positions[previous_id]
    positions.erase(previous_id)
    editor_state["node_positions"] = positions

  for node in _nodes():
    if node is not Dictionary:
      continue
    if String(node.get("next", "")) == previous_id:
      node["next"] = new_id
    var options: Variant = node.get("options", [])
    if options is Array:
      for option in options:
        if option is Dictionary and String(option.get("next", "")) == previous_id:
          option["next"] = new_id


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
      return {"id": node_id, "type": "choice", "options": [{"text": "选项一", "next": ""}, {"text": "选项二", "next": ""}]}
    "end":
      return {"id": node_id, "type": "end", "title": "新的结尾"}
    "background":
      return {"id": node_id, "type": "background", "name": "背景", "path": "", "next": ""}
    "character":
      return {"id": node_id, "type": "character", "name": "角色图片", "path": "", "next": ""}
    "bgm":
      return {"id": node_id, "type": "bgm", "name": "BGM", "path": "", "next": ""}
    _:
      return {"id": node_id, "type": "dialogue", "speaker": "角色", "text": "请输入这句对白。", "next": ""}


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
    options.append({"text": parts[0].strip_edges(), "next": parts[1].strip_edges() if parts.size() > 1 else ""})
  return options


func _on_delete_node_pressed() -> void:
  if selected_index < 0 or selected_index >= _nodes().size():
    _set_status("当前没有可删除的节点")
    return
  var removed_id := String(_selected_node().get("id", ""))
  _nodes().remove_at(selected_index)
  var positions: Dictionary = editor_state.get("node_positions", {})
  positions.erase(removed_id)
  editor_state["node_positions"] = positions
  _remove_node_references(removed_id)
  if _nodes().is_empty():
    _nodes().append(_build_default_node("start", "dialogue"))
  selected_index = clamp(selected_index, 0, _nodes().size() - 1)
  _populate_node_graph()
  _select_node(selected_index)
  _set_status("已删除节点：%s" % removed_id)


func _remove_node_references(removed_id: String) -> void:
  if String(story.get("entry_node_id", "")) == removed_id:
    story["entry_node_id"] = String(_nodes()[0].get("id", "start"))
  for node in _nodes():
    if node is not Dictionary:
      continue
    if String(node.get("next", "")) == removed_id:
      node["next"] = ""
    var options: Variant = node.get("options", [])
    if options is Array:
      for option in options:
        if option is Dictionary and String(option.get("next", "")) == removed_id:
          option["next"] = ""


func _on_save_pressed() -> void:
  if _save_project_data():
    _set_status("工程已保存")
  else:
    _set_status("保存失败")


func _on_preview_pressed() -> void:
  if not _save_project_data():
    _set_status("预览前保存失败")
    return
  SessionState.open_preview(project_id, metadata, story, editor_state, "project")
  get_tree().change_scene_to_file(PREVIEW_SCENE_PATH)


func _begin_export(kind: String) -> void:
  if not _save_project_data():
    _set_status("导出前保存失败")
    return
  pending_export_kind = kind
  var title := _safe_filename(String(metadata.get("title", "untitled")))
  export_dialog.current_file = "%s.%s" % [title, "gala-project" if kind == "project" else "gala-game"]
  export_dialog.title = "导出%s" % ("制作包" if kind == "project" else "分享包")
  export_dialog.popup_centered_ratio(0.72)


func _on_export_file_selected(path: String) -> void:
  if pending_export_kind.is_empty():
    return
  var payload: Dictionary = library.build_project_package(metadata, story, editor_state, assets) if pending_export_kind == "project" else library.build_game_package(metadata, story, assets)
  if library.write_package_archive(path, payload):
    _set_status("导出完成：%s" % path.get_file())
  else:
    _set_status("导出失败")
  pending_export_kind = ""


func _save_project_data() -> bool:
  _apply_form_changes()
  editor_state["selected_node_id"] = String(_selected_node().get("id", "")) if selected_index >= 0 else ""
  return library.save_project(project_id, metadata, story, editor_state, assets)


func _safe_filename(text: String) -> String:
  var value := text.strip_edges()
  if value.is_empty():
    value = "untitled"
  for invalid in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
    value = value.replace(invalid, "_")
  return value


func _on_library_import_pressed() -> void:
  pending_import_target = "library"
  import_type_menu.position = Vector2i(library_import_button.get_screen_position() + Vector2(0, library_import_button.size.y + 4))
  import_type_menu.popup()


func _on_node_import_asset_pressed() -> void:
  pending_import_target = "node"
  import_type_menu.position = Vector2i(import_asset_button.get_screen_position() + Vector2(0, import_asset_button.size.y + 4))
  import_type_menu.popup()


func _on_import_type_menu_id_pressed(action_id: int) -> void:
  if action_id < 0 or action_id >= LIBRARY_ASSET_TYPES.size():
    return
  pending_asset_type = String(LIBRARY_ASSET_TYPES[action_id].get("id", "background"))
  import_asset_dialog.title = "导入%s" % _asset_type_label(pending_asset_type)
  import_asset_dialog.popup_centered_ratio(0.72)


func _on_import_asset_file_selected(path: String) -> void:
  var result: Dictionary = library.import_project_asset(project_id, path, pending_asset_type)
  if not result.get("ok", false):
    _set_status("素材导入失败")
    return
  assets = library.load_project(project_id).get("assets", {}).duplicate(true)
  _refresh_library_assets()
  _refresh_asset_list()
  var asset: Dictionary = result.get("asset", {})
  if pending_import_target == "node" and _asset_type_for_current_node() == String(asset.get("type", "")):
    _apply_asset_to_form(asset)
  _set_status("素材已导入：%s" % String(asset.get("name", path.get_file())))
  pending_import_target = "node"


func _on_library_delete_pressed() -> void:
  var asset := _selected_library_asset()
  if asset.is_empty():
    _set_status("当前没有选中的素材")
    return
  _delete_library_asset(asset)


func _refresh_library_assets() -> void:
  library_assets = _all_library_assets_grouped()
  if library_list.has_method("set_assets"):
    library_list.call("set_assets", library_assets)
  else:
    library_list.clear()
    for asset in library_assets:
      library_list.add_item("%s | %s" % [String(asset.get("name", "未命名素材")), String(asset.get("source_file", ""))])
  if not library_assets.is_empty():
    if _asset_by_id(library_selected_asset_id).is_empty():
      library_selected_asset_id = String(library_assets[0].get("id", ""))
    _select_library_asset_by_id(library_selected_asset_id)


func _refresh_asset_list() -> void:
  asset_list.clear()
  visible_assets = _assets_for_type(_asset_type_for_current_node())
  for asset in visible_assets:
    asset_list.add_item("%s | %s" % [String(asset.get("name", "未命名素材")), String(asset.get("source_file", ""))])


func _assets_for_type(asset_type: String) -> Array:
  match asset_type:
    "background":
      return assets.get("backgrounds", [])
    "character":
      return assets.get("characters", [])
    "bgm":
      return assets.get("bgm", [])
    "reference":
      return assets.get("references", [])
    "expression":
      return assets.get("expressions", [])
    "cg":
      return assets.get("cgs", [])
    "voice":
      return assets.get("voices", [])
    "sfx":
      return assets.get("sfx", [])
    "ui":
      return assets.get("ui", [])
    "video":
      return assets.get("videos", [])
    _:
      return []


func _asset_type_for_current_node() -> String:
  var node_type := _selected_node_type()
  return node_type if node_type in ["background", "character", "bgm"] else "background"


func _apply_asset_to_form(asset: Dictionary) -> void:
  resource_name_value.text = String(asset.get("name", ""))
  resource_path_value.text = String(asset.get("path", ""))
  node_name_value.text = String(asset.get("name", ""))
  _apply_form_changes()


func _on_story_graph_asset_dropped(asset: Dictionary, _position: Vector2) -> void:
  if asset.is_empty():
    return
  if _selected_node_type() in ["background", "character", "bgm"]:
    _apply_asset_to_form(asset)
    _set_status("素材已填入当前节点")


func _on_asset_selected(index: int) -> void:
  if index >= 0 and index < visible_assets.size():
    _apply_asset_to_form(visible_assets[index])


func _on_apply_asset_pressed() -> void:
  var index := asset_list.get_selected_items()
  if index.is_empty():
    _set_status("当前没有可应用的素材")
    return
  _on_asset_selected(index[0])


func _on_library_item_selected(index: int) -> void:
  var asset := _library_asset_at_index(index)
  if not asset.is_empty():
    library_selected_asset_id = String(asset.get("id", ""))


func _on_library_item_activated(index: int) -> void:
  var asset := _library_asset_at_index(index)
  if asset.is_empty():
    return
  library_selected_asset_id = String(asset.get("id", ""))
  if _asset_type_for_current_node() == String(asset.get("type", "")):
    _apply_asset_to_form(asset)
    _set_status("素材已填入当前节点")


func _on_library_context_requested(asset: Dictionary, screen_position: Vector2) -> void:
  if asset.is_empty():
    return
  library_selected_asset_id = String(asset.get("id", ""))
  context_asset_id = library_selected_asset_id
  asset_context_menu.position = Vector2i(screen_position)
  asset_context_menu.popup()


func _on_asset_context_menu_id_pressed(action_id: int) -> void:
  var asset := _asset_by_id(context_asset_id)
  if asset.is_empty():
    return
  if action_id == ASSET_CONTEXT_APPLY:
    _apply_asset_to_form(asset)
    _set_status("素材已填入当前节点")
  elif action_id == ASSET_CONTEXT_DELETE:
    _delete_library_asset(asset)


func _selected_library_asset() -> Dictionary:
  return _asset_by_id(library_selected_asset_id)


func _asset_by_id(asset_id: String) -> Dictionary:
  for asset in library_assets:
    if String(asset.get("id", "")) == asset_id:
      return asset
  return {}


func _library_asset_at_index(index: int) -> Dictionary:
  if library_list.has_method("get_asset"):
    return library_list.call("get_asset", index)
  return library_assets[index] if index >= 0 and index < library_assets.size() else {}


func _select_library_asset_by_id(asset_id: String) -> void:
  for index in range(library_assets.size()):
    if String(library_assets[index].get("id", "")) == asset_id:
      library_selected_asset_id = asset_id
      library_list.select(index)
      return


func _delete_library_asset(asset: Dictionary) -> void:
  var result := library.delete_project_asset(project_id, String(asset.get("id", "")), String(asset.get("type", "")))
  if not result.get("ok", false):
    _set_status("素材删除失败")
    return
  assets = library.load_project(project_id).get("assets", {}).duplicate(true)
  _refresh_library_assets()
  _refresh_asset_list()
  _set_status("已删除素材：%s" % String(asset.get("name", "未命名素材")))


func _all_library_assets_grouped() -> Array:
  var grouped_assets: Array = []
  for asset_type in LIBRARY_ASSET_TYPES:
    var asset_type_id := String(asset_type.get("id", ""))
    for asset in _assets_for_type(asset_type_id):
      if asset is Dictionary:
        var normalized: Dictionary = asset.duplicate(true)
        normalized["type"] = asset_type_id
        grouped_assets.append(normalized)
  return grouped_assets


func _asset_type_label(asset_type: String) -> String:
  for item in LIBRARY_ASSET_TYPES:
    if String(item.get("id", "")) == asset_type:
      return String(item.get("label", "资源"))
  return "资源"


func _go_back() -> void:
  SessionState.clear_preview()
  SessionState.clear_project()
  get_tree().change_scene_to_file(APP_SCENE_PATH)


func _set_status(message: String) -> void:
  status_label.text = message


func _load_texture_from_path(path: String) -> Texture2D:
  if path.is_empty() or not FileAccess.file_exists(path):
    return null
  var image := Image.new()
  if image.load(path) != OK:
    return null
  return ImageTexture.create_from_image(image)


func _toggle_left_sidebar() -> void:
  left_sidebar_collapsed = not left_sidebar_collapsed
  _apply_left_sidebar_state(true)


func _apply_left_sidebar_state(animated: bool) -> void:
  var target_width := LEFT_SIDEBAR_COLLAPSED_WIDTH if left_sidebar_collapsed else LEFT_SIDEBAR_EXPANDED_WIDTH
  left_collapse_button.text = "<"
  left_expand_button.text = ">"
  node_scroll.horizontal_scroll_mode = 0
  if animated:
    var tween := create_tween()
    tween.tween_property(node_card, "custom_minimum_size:x", 0.0 if left_sidebar_collapsed else target_width, SIDEBAR_TWEEN_DURATION)
    tween.parallel().tween_property(body_split, "split_offset", target_width, SIDEBAR_TWEEN_DURATION)
    tween.tween_callback(func() -> void:
      node_card.visible = not left_sidebar_collapsed
      left_collapsed_card.visible = left_sidebar_collapsed
    )
  else:
    node_card.custom_minimum_size.x = 0.0 if left_sidebar_collapsed else target_width
    body_split.split_offset = target_width
    node_card.visible = not left_sidebar_collapsed
    left_collapsed_card.visible = left_sidebar_collapsed


func _toggle_right_panel() -> void:
  right_panel_collapsed = not right_panel_collapsed
  _apply_right_panel_state(true)


func _apply_right_panel_state(animated: bool) -> void:
  var target_width := RIGHT_PANEL_COLLAPSED_WIDTH if right_panel_collapsed else RIGHT_PANEL_EXPANDED_WIDTH
  right_collapse_button.text = ">"
  right_expand_button.text = "<"
  meta_scroll.horizontal_scroll_mode = 0
  if animated:
    var tween := create_tween()
    tween.tween_property(meta_card, "custom_minimum_size:x", 0.0 if right_panel_collapsed else target_width, SIDEBAR_TWEEN_DURATION)
    tween.tween_callback(func() -> void:
      meta_card.visible = not right_panel_collapsed
      right_collapsed_card.visible = right_panel_collapsed
      _update_overlay_positions()
    )
  else:
    meta_card.custom_minimum_size.x = 0.0 if right_panel_collapsed else target_width
    meta_card.visible = not right_panel_collapsed
    right_collapsed_card.visible = right_panel_collapsed
    _update_overlay_positions()


func _toggle_node_editor() -> void:
  node_editor_collapsed = not node_editor_collapsed
  _apply_node_editor_state(true)


func _apply_node_editor_state(animated: bool) -> void:
  node_editor_collapse_button.text = "v"
  node_editor_expand_button.text = "^"
  if animated:
    var tween := create_tween()
    tween.tween_property(node_editor_card, "custom_minimum_size:y", 0.0 if node_editor_collapsed else 480.0, SIDEBAR_TWEEN_DURATION)
    tween.tween_callback(func() -> void:
      node_editor_card.visible = not node_editor_collapsed
      node_editor_collapsed_card.visible = node_editor_collapsed
      _update_overlay_positions()
    )
  else:
    node_editor_card.custom_minimum_size.y = 0.0 if node_editor_collapsed else 480.0
    node_editor_card.visible = not node_editor_collapsed
    node_editor_collapsed_card.visible = node_editor_collapsed
    _update_overlay_positions()


func _notification(what: int) -> void:
  if what == NOTIFICATION_RESIZED:
    _update_overlay_positions()


func _update_overlay_positions() -> void:
  if not is_node_ready():
    return

  if right_collapsed_card.visible:
    var editor_rect := editor_area.get_global_rect()
    right_collapsed_card.global_position = Vector2(editor_rect.position.x + editor_rect.size.x - 34.0, editor_rect.position.y + 8.0)

  if node_editor_collapsed_card.visible:
    var editor_rect := editor_area.get_global_rect()
    node_editor_collapsed_card.global_position = Vector2(editor_rect.position.x + editor_rect.size.x - 48.0, editor_rect.position.y + editor_rect.size.y - 48.0)


func _toggle_header() -> void:
  header_collapsed = not header_collapsed
  _apply_header_state(true)


func _apply_header_state(animated: bool) -> void:
  var target_height := 0.0 if header_collapsed else HEADER_EXPANDED_HEIGHT
  header_collapse_button.text = "v" if header_collapsed else "^"
  header_expand_button.text = "v"

  if animated:
    var tween := create_tween()
    tween.tween_property(header_card, "custom_minimum_size:y", target_height, HEADER_TWEEN_DURATION)
    tween.tween_callback(func() -> void:
      header_card.visible = not header_collapsed
      header_collapsed_row.visible = header_collapsed
    )
  else:
    header_card.custom_minimum_size.y = target_height
    header_card.visible = not header_collapsed
    header_collapsed_row.visible = header_collapsed

  if not header_collapsed:
    header_card.custom_minimum_size.y = HEADER_EXPANDED_HEIGHT
  else:
    header_card.custom_minimum_size.y = 0.0
