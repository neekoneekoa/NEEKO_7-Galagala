extends GraphEdit
class_name StoryGraph

signal story_node_selected(node_id: String)
signal request_add_asset(asset: Dictionary, position: Vector2)
signal graph_context_requested(screen_position: Vector2, graph_position: Vector2, node_id: String)

var node_entries: Array = []
var node_positions: Dictionary = {}
var selected_node_id := ""


func set_graph_data(nodes: Array, positions: Dictionary, selected_id: String) -> void:
  node_entries = nodes.duplicate(true)
  node_positions = positions.duplicate(true)
  selected_node_id = selected_id
  _rebuild()


func _rebuild() -> void:
  for child in get_children():
    if child is GraphNode:
      child.queue_free()

  await get_tree().process_frame
  for node in node_entries:
    if node is Dictionary:
      _create_node(node)


func _create_node(node: Dictionary) -> void:
  var node_id := String(node.get("id", "node"))
  var node_type := String(node.get("type", "dialogue"))
  var title := "%s  ·  %s" % [node_id, node_type]
  var graph_node := GraphNode.new()
  graph_node.name = node_id
  graph_node.title = title
  graph_node.position_offset = node_positions.get(node_id, Vector2(80.0 + node_entries.find(node) * 20.0, 80.0 + node_entries.find(node) * 20.0))
  graph_node.resizable = true
  graph_node.draggable = true
  graph_node.set_meta("node_id", node_id)
  graph_node.size = Vector2(220, 140)
  graph_node.gui_input.connect(func(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed:
      if event.button_index == MOUSE_BUTTON_LEFT:
        story_node_selected.emit(node_id)
      elif event.button_index == MOUSE_BUTTON_RIGHT:
        graph_context_requested.emit(graph_node.get_screen_position() + event.position, graph_node.position_offset, node_id)
        graph_node.accept_event()
  )
  var body := VBoxContainer.new()
  body.offset_left = 8
  body.offset_top = 26
  body.offset_right = 210
  body.offset_bottom = 132
  var summary := Label.new()
  summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
  summary.text = _node_summary(node)
  body.add_child(summary)
  graph_node.add_child(body)
  add_child(graph_node)


func _node_summary(node: Dictionary) -> String:
  var node_type := String(node.get("type", "dialogue"))
  match node_type:
    "dialogue":
      return "%s\n%s" % [String(node.get("speaker", "旁白")), String(node.get("text", ""))]
    "choice":
      return "分支节点\n%s" % _choice_count(node)
    "end":
      return String(node.get("title", "结尾"))
    "background", "character", "bgm", "cg":
      return String(node.get("name", "资源节点"))
    _:
      return String(node.get("name", node_type))


func _choice_count(node: Dictionary) -> String:
  var options: Variant = node.get("options", [])
  if options is Array:
    return "%d 个选项" % options.size()
  return "0 个选项"


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
  return data is Dictionary and String(data.get("kind", "")) == "asset"


func _drop_data(at_position: Vector2, data: Variant) -> void:
  if not (data is Dictionary):
    return
  request_add_asset.emit(data.get("asset", {}), at_position)


func _gui_input(event: InputEvent) -> void:
  if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
    graph_context_requested.emit(get_screen_position() + event.position, scroll_offset + event.position / zoom, "")
