extends Control

const KIND_PROJECT := "project"
const KIND_GAME := "game"
const LibraryServiceRef = preload("res://scripts/core/library_service.gd")
const EDITOR_SCENE_PATH := "res://scenes/editor/project_editor.tscn"
const PREVIEW_SCENE_PATH := "res://scenes/runtime/story_preview.tscn"
const TITLE_MENU_SCENE_PATH := "res://scenes/runtime/title_menu.tscn"
const CONTEXT_ACTION_OPEN := 0
const CONTEXT_ACTION_DELETE := 1

@onready var library_tabs: TabContainer = %LibraryTabs
@onready var creations_list: ItemList = %CreationsList
@onready var games_list: ItemList = %GamesList
@onready var detail_cover: TextureRect = %DetailCover
@onready var detail_cover_hint: Label = %DetailCoverHint
@onready var detail_title: Label = %DetailTitle
@onready var detail_kind: Label = %DetailKind
@onready var detail_meta: Label = %DetailMeta
@onready var detail_path: Label = %DetailPath
@onready var detail_description: Label = %DetailDescription
@onready var status_label: Label = %StatusLabel
@onready var footer_label: Label = %FooterLabel
@onready var open_button: Button = %OpenButton
@onready var delete_button: Button = %DeleteButton
@onready var import_dialog: FileDialog = %ImportDialog
@onready var context_menu: PopupMenu = %EntryContextMenu

var library = LibraryServiceRef.new()
var entries_by_kind := {
  KIND_PROJECT: [],
  KIND_GAME: []
}
var selected_indices := {
  KIND_PROJECT: -1,
  KIND_GAME: -1
}
var context_kind := KIND_PROJECT
var context_index := -1


func _ready() -> void:
  library.setup()
  %NewProjectButton.pressed.connect(_on_new_project_pressed)
  %ImportGameButton.pressed.connect(_on_import_pressed)
  %RefreshButton.pressed.connect(_reload_library)
  open_button.pressed.connect(_on_open_pressed)
  delete_button.pressed.connect(_on_delete_pressed)
  library_tabs.tab_changed.connect(_on_tab_changed)
  creations_list.item_selected.connect(func(index: int) -> void: _on_item_selected(KIND_PROJECT, index))
  games_list.item_selected.connect(func(index: int) -> void: _on_item_selected(KIND_GAME, index))
  creations_list.item_clicked.connect(func(index: int, at_position: Vector2, mouse_button_index: int) -> void: _on_item_clicked(KIND_PROJECT, index, at_position, mouse_button_index))
  games_list.item_clicked.connect(func(index: int, at_position: Vector2, mouse_button_index: int) -> void: _on_item_clicked(KIND_GAME, index, at_position, mouse_button_index))
  creations_list.item_activated.connect(func(index: int) -> void: _on_item_activated(KIND_PROJECT, index))
  games_list.item_activated.connect(func(index: int) -> void: _on_item_activated(KIND_GAME, index))
  import_dialog.file_selected.connect(_on_import_file_selected)
  context_menu.id_pressed.connect(_on_context_menu_id_pressed)
  _setup_context_menu()
  _reload_library()
  _set_status("作品库已经就绪。现在可以创建工程、双击打开作品，或在列表中右键进行更多操作。")


func _on_new_project_pressed() -> void:
  var project_count: int = entries_by_kind[KIND_PROJECT].size() + 1
  var title := "新建作品 %d" % project_count
  var metadata: Dictionary = library.create_blank_project(title)
  _reload_library()
  library_tabs.current_tab = 0
  _select_entry(KIND_PROJECT, _find_entry_index(KIND_PROJECT, metadata.get("id", "")))
  _set_status("已创建制作版工程：%s" % metadata.get("title", "未命名作品"))


func _on_import_pressed() -> void:
  import_dialog.popup_centered_ratio(0.72)
  _set_status("选择一个 .gala-project、.gala-game 或原型 JSON 包进行导入。")


func _on_import_file_selected(path: String) -> void:
  var result: Dictionary = library.import_entry(path)
  if not result.get("ok", false):
    _set_status("导入失败：%s" % result.get("error", "未知错误"))
    return

  var metadata: Dictionary = result.get("metadata", {})
  var kind := String(metadata.get("kind", KIND_GAME))
  _reload_library()
  library_tabs.current_tab = 0 if kind == KIND_PROJECT else 1
  _select_entry(kind, _find_entry_index(kind, metadata.get("id", "")))
  _set_status("已导入作品：%s" % metadata.get("title", "未命名作品"))


func _on_open_pressed() -> void:
  var entry := _get_selected_entry()
  if entry.is_empty():
    _set_status("请先选中一个作品。")
    return

  var kind := String(entry.get("kind", ""))
  if kind == KIND_PROJECT:
    SessionState.open_project(String(entry.get("id", "")))
    get_tree().change_scene_to_file(EDITOR_SCENE_PATH)
    return

  var payload := library.load_game(String(entry.get("id", "")))
  if payload.is_empty():
    _set_status("无法读取当前分享版作品。")
    return
  SessionState.open_preview(
    String(entry.get("id", "")),
    payload.get("metadata", {}),
    payload.get("story", {}),
    {},
    KIND_GAME
  )
  get_tree().change_scene_to_file(TITLE_MENU_SCENE_PATH)


func _on_delete_pressed() -> void:
  var entry := _get_selected_entry()
  if entry.is_empty():
    _set_status("当前没有可删除的作品。")
    return

  var kind := String(entry.get("kind", ""))
  var title := String(entry.get("title", "未命名作品"))
  var id := String(entry.get("id", ""))
  if library.delete_entry(kind, id):
    selected_indices[kind] = -1
    _reload_library()
    _set_status("已删除：%s" % title)
  else:
    _set_status("删除失败：%s" % title)


func _on_tab_changed(_tab: int) -> void:
  _sync_selection()


func _on_item_selected(kind: String, index: int) -> void:
  selected_indices[kind] = index
  _update_detail_panel()


func _on_item_clicked(kind: String, index: int, at_position: Vector2, mouse_button_index: int) -> void:
  _select_entry(kind, index)
  if mouse_button_index == MOUSE_BUTTON_RIGHT:
    _show_context_menu(kind, index, _list_for_kind(kind).get_screen_position() + at_position)


func _on_item_activated(kind: String, index: int) -> void:
  _select_entry(kind, index)
  _open_entry(kind, index)


func _reload_library() -> void:
  entries_by_kind[KIND_PROJECT] = library.list_entries(KIND_PROJECT)
  entries_by_kind[KIND_GAME] = library.list_entries(KIND_GAME)
  _populate_list(creations_list, entries_by_kind[KIND_PROJECT])
  _populate_list(games_list, entries_by_kind[KIND_GAME])
  library_tabs.set_tab_title(0, "我的创作 (%d)" % entries_by_kind[KIND_PROJECT].size())
  library_tabs.set_tab_title(1, "我的游戏 (%d)" % entries_by_kind[KIND_GAME].size())
  _sync_selection()


func _populate_list(list_widget: ItemList, entries: Array) -> void:
  list_widget.clear()
  for entry in entries:
    var title := String(entry.get("title", "未命名作品"))
    var author := String(entry.get("author", "未署名"))
    list_widget.add_item("%s  ·  %s" % [title, author])


func _sync_selection() -> void:
  var kind := _active_kind()
  var entries: Array = entries_by_kind[kind]
  var index := int(selected_indices.get(kind, -1))
  if entries.is_empty():
    selected_indices[kind] = -1
    _update_detail_panel()
    return

  if index < 0 or index >= entries.size():
    index = 0
    selected_indices[kind] = index

  var list_widget := _list_for_kind(kind)
  if not list_widget.is_selected(index):
    list_widget.select(index)
  _update_detail_panel()


func _select_entry(kind: String, index: int) -> void:
  selected_indices[kind] = index
  _sync_selection()


func _update_detail_panel() -> void:
  var entry := _get_selected_entry()
  if entry.is_empty():
    detail_title.text = "还没有作品"
    detail_kind.text = "先从“新建作品”开始，生成你的第一个制作版工程。"
    detail_meta.text = "支持同时保存多个工程与多个分享版作品。"
    detail_path.text = "本地库位置：user://library"
    detail_description.text = "当前已经具备工程创建、导入、删除、编辑、试玩和标准包导出能力。"
    detail_cover.texture = null
    detail_cover_hint.text = "封面会显示在这里。"
    open_button.text = "打开编辑器"
    open_button.disabled = true
    delete_button.disabled = true
    footer_label.text = "当前里程碑：本地作品库 / 制作版创建 / 编辑器入口"
    return

  var kind := String(entry.get("kind", ""))
  var version := String(entry.get("version", "0.1.0"))
  var author := String(entry.get("author", "未署名"))
  var updated_at := String(entry.get("updated_at", ""))
  detail_title.text = String(entry.get("title", "未命名作品"))
  detail_kind.text = "类型：%s" % ("制作版工程" if kind == KIND_PROJECT else "分享版作品")
  detail_meta.text = "作者：%s\n版本：%s\n更新时间：%s" % [author, version, updated_at]
  detail_path.text = "存储位置：%s" % String(entry.get("library_path", "user://library"))
  detail_description.text = String(entry.get("description", "暂无简介"))
  detail_cover.texture = _load_texture_from_path(String(entry.get("cover_path", "")))
  detail_cover_hint.text = "" if detail_cover.texture != null else "这个作品还没有封面。"
  open_button.text = "打开编辑器" if kind == KIND_PROJECT else "开始游玩"
  open_button.disabled = false
  delete_button.disabled = false
  footer_label.text = "双击可直接打开，右键可打开菜单。当前里程碑：本地作品库 / 编辑器 / 运行器 / 标准包导入导出"


func _get_selected_entry() -> Dictionary:
  var kind := _active_kind()
  var entries: Array = entries_by_kind[kind]
  var index := int(selected_indices.get(kind, -1))
  if index < 0 or index >= entries.size():
    return {}
  return entries[index]


func _find_entry_index(kind: String, id: String) -> int:
  var entries: Array = entries_by_kind[kind]
  for index in range(entries.size()):
    if String(entries[index].get("id", "")) == id:
      return index
  return -1


func _active_kind() -> String:
  return KIND_PROJECT if library_tabs.current_tab == 0 else KIND_GAME


func _list_for_kind(kind: String) -> ItemList:
  return creations_list if kind == KIND_PROJECT else games_list


func _set_status(message: String) -> void:
  status_label.text = message


func _setup_context_menu() -> void:
  context_menu.clear()
  context_menu.add_item("打开", CONTEXT_ACTION_OPEN)
  context_menu.add_separator()
  context_menu.add_item("删除", CONTEXT_ACTION_DELETE)


func _show_context_menu(kind: String, index: int, screen_position: Vector2) -> void:
  context_kind = kind
  context_index = index
  var open_label := "打开编辑器" if kind == KIND_PROJECT else "开始游玩"
  context_menu.set_item_text(context_menu.get_item_index(CONTEXT_ACTION_OPEN), open_label)
  context_menu.position = Vector2i(screen_position)
  context_menu.popup()


func _on_context_menu_id_pressed(action_id: int) -> void:
  if context_index < 0:
    return

  match action_id:
    CONTEXT_ACTION_OPEN:
      _open_entry(context_kind, context_index)
    CONTEXT_ACTION_DELETE:
      _delete_entry(context_kind, context_index)


func _open_entry(kind: String, index: int) -> void:
  var entry := _entry_for(kind, index)
  if entry.is_empty():
    _set_status("请先选中一个作品。")
    return

  selected_indices[kind] = index
  var entry_kind := String(entry.get("kind", ""))
  if entry_kind == KIND_PROJECT:
    SessionState.open_project(String(entry.get("id", "")))
    get_tree().change_scene_to_file(EDITOR_SCENE_PATH)
    return

  var payload := library.load_game(String(entry.get("id", "")))
  if payload.is_empty():
    _set_status("无法读取当前分享版作品。")
    return
  SessionState.open_preview(
    String(entry.get("id", "")),
    payload.get("metadata", {}),
    payload.get("story", {}),
    {},
    KIND_GAME
  )
  get_tree().change_scene_to_file(TITLE_MENU_SCENE_PATH)


func _delete_entry(kind: String, index: int) -> void:
  var entry := _entry_for(kind, index)
  if entry.is_empty():
    _set_status("当前没有可删除的作品。")
    return

  selected_indices[kind] = index
  var title := String(entry.get("title", "未命名作品"))
  var id := String(entry.get("id", ""))
  if library.delete_entry(kind, id):
    selected_indices[kind] = -1
    context_index = -1
    _reload_library()
    _set_status("已删除：%s" % title)
  else:
    _set_status("删除失败：%s" % title)


func _entry_for(kind: String, index: int) -> Dictionary:
  var entries: Array = entries_by_kind[kind]
  if index < 0 or index >= entries.size():
    return {}
  return entries[index]


func _load_texture_from_path(path: String) -> Texture2D:
  if path.is_empty() or not FileAccess.file_exists(path):
    return null
  var image := Image.new()
  if image.load(path) != OK:
    return null
  return ImageTexture.create_from_image(image)
