extends RefCounted
class_name LibraryService

const FORMAT_VERSION := 1
const KIND_PROJECT := "project"
const KIND_GAME := "game"

const ROOT_DIR := "user://library"
const CREATIONS_DIR := ROOT_DIR + "/creations"
const GAMES_DIR := ROOT_DIR + "/games"
const ASSET_BUCKETS := [
  "backgrounds",
  "characters",
  "expressions",
  "cgs",
  "references",
  "bgm",
  "voices",
  "sfx",
  "ui",
  "videos",
]

var rng := RandomNumberGenerator.new()


func _init() -> void:
  rng.randomize()


func setup() -> void:
  _ensure_dir(ROOT_DIR)
  _ensure_dir(CREATIONS_DIR)
  _ensure_dir(GAMES_DIR)


func list_entries(kind: String) -> Array:
  setup()
  var entries: Array = []
  var base_dir := _dir_for_kind(kind)
  var dir := DirAccess.open(base_dir)
  if dir == null:
    return entries

  dir.list_dir_begin()
  var name := dir.get_next()
  while name != "":
    if dir.current_is_dir() and not name.begins_with("."):
      var metadata_path := "%s/%s/%s" % [base_dir, name, _metadata_filename(kind)]
      if FileAccess.file_exists(metadata_path):
        var metadata := _read_json_file(metadata_path)
        if not metadata.is_empty():
          metadata["kind"] = kind
          metadata["library_path"] = _human_library_path(kind, name)
          entries.append(metadata)
    name = dir.get_next()
  dir.list_dir_end()

  entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
    return String(a.get("updated_at", "")) > String(b.get("updated_at", ""))
  )
  return entries


func create_blank_project(title: String, author: String = "作者") -> Dictionary:
  setup()
  var entry_id := _generate_id("proj")
  var project_dir := _project_dir(entry_id)
  _ensure_project_dirs(project_dir)

  var metadata := _build_metadata(KIND_PROJECT, entry_id, title, author)
  _write_json_file(project_dir.path_join("project.json"), metadata)
  _write_json_file(project_dir.path_join("story/nodes.json"), _default_story_graph())
  _write_json_file(project_dir.path_join("meta/editor.json"), {
    "selected_node_id": "start",
    "zoom": 1.0,
    "format_version": FORMAT_VERSION
  })
  _write_json_file(project_dir.path_join("assets/index.json"), _empty_asset_index())
  return metadata


func import_entry(source_path: String) -> Dictionary:
  setup()
  var extension := source_path.get_extension().to_lower()
  if extension not in ["gala-project", "gala-game", "json"]:
    return {
      "ok": false,
      "error": "暂时只支持导入 .gala-project、.gala-game 或 .json 文件"
    }

  var package_result := _read_package_payload(source_path)
  if not package_result.get("ok", false):
    return {
      "ok": false,
      "error": String(package_result.get("error", "无法读取导入包"))
    }

  var payload: Dictionary = package_result.get("payload", {})
  if payload.is_empty():
    return {
      "ok": false,
      "error": "导入包无效"
    }

  var kind := String(payload.get("kind", ""))
  if kind == "":
    kind = KIND_PROJECT if extension == "gala-project" else KIND_GAME
  if kind not in [KIND_PROJECT, KIND_GAME]:
    if package_result.get("is_archive", false):
      var invalid_kind_reader: ZIPReader = package_result.get("reader")
      invalid_kind_reader.close()
    return {
      "ok": false,
      "error": "导入包缺少有效 kind 字段"
    }

  var entry_id := _generate_id("proj" if kind == KIND_PROJECT else "game")
  var entry_dir := _dir_for_kind(kind).path_join(entry_id)
  _ensure_dir(entry_dir)
  _ensure_dir(entry_dir.path_join("imports"))
  _ensure_dir(entry_dir.path_join("saves"))
  if kind == KIND_PROJECT:
    _ensure_project_dirs(entry_dir)
  else:
    _ensure_dir(entry_dir.path_join("runtime"))
    _ensure_dir(entry_dir.path_join("assets"))

  var title := String(payload.get("title", "导入作品"))
  var author := String(payload.get("author", "未署名"))
  var metadata := _build_metadata(kind, entry_id, title, author)
  metadata["description"] = String(payload.get("description", "通过导入进入本地作品库"))
  metadata["source_package"] = source_path.get_file()
  metadata["version"] = String(payload.get("version", "0.1.0"))
  var payload_metadata: Variant = payload.get("metadata", {})
  if payload_metadata is Dictionary and payload_metadata.has("reference_asset_id"):
    metadata["reference_asset_id"] = String(payload_metadata.get("reference_asset_id", ""))

  var copied := DirAccess.copy_absolute(source_path, entry_dir.path_join("imports").path_join(source_path.get_file()))
  if copied != OK:
    if package_result.get("is_archive", false):
      var copy_failed_reader: ZIPReader = package_result.get("reader")
      copy_failed_reader.close()
    return {
      "ok": false,
      "error": "导入包复制失败"
    }

  var package_assets := _normalize_asset_index(payload.get("assets", {}))
  var copied_assets_result: Dictionary
  if package_result.get("is_archive", false):
    var archive_reader: ZIPReader = package_result.get("reader")
    copied_assets_result = _extract_archive_assets(archive_reader, entry_dir, package_assets)
    var cover_result := _extract_archive_cover(archive_reader, entry_dir, payload)
    if cover_result.get("ok", false):
      metadata["cover_path"] = String(cover_result.get("path", ""))
    archive_reader.close()
  else:
    copied_assets_result = _copy_package_assets(entry_dir, package_assets)
    var cover_result := _copy_package_cover(entry_dir, payload)
    if cover_result.get("ok", false):
      metadata["cover_path"] = String(cover_result.get("path", ""))
  var imported_assets: Dictionary = copied_assets_result.get("assets", _empty_asset_index())
  var asset_path_map: Dictionary = copied_assets_result.get("path_map", {})
  var package_story: Dictionary = _rewrite_story_asset_paths(
    payload.get("story", _default_story_graph()),
    asset_path_map
  )

  if kind == KIND_PROJECT:
    _write_json_file(entry_dir.path_join("project.json"), metadata)
    _write_json_file(entry_dir.path_join("story/nodes.json"), package_story)
    _write_json_file(entry_dir.path_join("meta/editor.json"), payload.get("editor", {
      "selected_node_id": "start",
      "zoom": 1.0,
      "format_version": FORMAT_VERSION
    }))
    _write_json_file(entry_dir.path_join("assets/index.json"), imported_assets)
  else:
    _write_json_file(entry_dir.path_join("game.json"), metadata)
    payload["story"] = package_story
    payload["assets"] = imported_assets
    _write_json_file(entry_dir.path_join("runtime/manifest.json"), payload)

  return {
    "ok": true,
    "metadata": metadata
  }


func load_project(entry_id: String) -> Dictionary:
  setup()
  if entry_id.is_empty():
    return {}

  var project_dir := _project_dir(entry_id)
  var metadata_path := project_dir.path_join("project.json")
  if not FileAccess.file_exists(metadata_path):
    return {}

  var metadata := _read_json_file(metadata_path)
  var story := _read_json_file(project_dir.path_join("story/nodes.json"))
  var editor_state := _read_json_file(project_dir.path_join("meta/editor.json"))
  var assets := _read_json_file(project_dir.path_join("assets/index.json"))
  if story.is_empty():
    story = _default_story_graph()
  if editor_state.is_empty():
    editor_state = {
      "selected_node_id": "start",
      "zoom": 1.0,
      "format_version": FORMAT_VERSION
    }
  if assets.is_empty():
    assets = _empty_asset_index()

  metadata["kind"] = KIND_PROJECT
  metadata["library_path"] = _human_library_path(KIND_PROJECT, entry_id)
  return {
    "metadata": metadata,
    "story": story,
    "editor_state": editor_state,
    "assets": assets
  }


func save_project(entry_id: String, metadata: Dictionary, story: Dictionary, editor_state: Dictionary, assets: Dictionary = {}) -> bool:
  setup()
  if entry_id.is_empty():
    return false

  var project_dir := _project_dir(entry_id)
  if not DirAccess.dir_exists_absolute(project_dir):
    return false

  var next_metadata := metadata.duplicate(true)
  next_metadata["kind"] = KIND_PROJECT
  next_metadata["id"] = entry_id
  next_metadata["format_version"] = FORMAT_VERSION
  next_metadata["updated_at"] = _timestamp()
  if not next_metadata.has("created_at"):
    next_metadata["created_at"] = next_metadata["updated_at"]
  if String(next_metadata.get("version", "")).is_empty():
    next_metadata["version"] = "0.1.0"

  var next_story := story.duplicate(true)
  if not next_story.has("entry_node_id"):
    next_story["entry_node_id"] = "start"
  if not next_story.has("nodes"):
    next_story["nodes"] = []

  var next_editor_state := editor_state.duplicate(true)
  next_editor_state["format_version"] = FORMAT_VERSION
  var next_assets := _normalize_asset_index(assets)

  _write_json_file(project_dir.path_join("project.json"), next_metadata)
  _write_json_file(project_dir.path_join("story/nodes.json"), next_story)
  _write_json_file(project_dir.path_join("meta/editor.json"), next_editor_state)
  _write_json_file(project_dir.path_join("assets/index.json"), next_assets)
  return true


func load_game(entry_id: String) -> Dictionary:
  setup()
  if entry_id.is_empty():
    return {}

  var game_dir := GAMES_DIR.path_join(entry_id)
  var metadata_path := game_dir.path_join("game.json")
  var manifest_path := game_dir.path_join("runtime/manifest.json")
  if not FileAccess.file_exists(metadata_path) or not FileAccess.file_exists(manifest_path):
    return {}

  var metadata: Dictionary = _read_json_file(metadata_path)
  var manifest: Dictionary = _read_json_file(manifest_path)
  var story_value: Variant = manifest.get("story", {})
  var story: Dictionary = story_value if story_value is Dictionary else {}
  metadata["kind"] = KIND_GAME
  metadata["library_path"] = _human_library_path(KIND_GAME, entry_id)
  return {
    "metadata": metadata,
    "story": story if story is Dictionary else {}
  }


func build_project_package(metadata: Dictionary, story: Dictionary, editor_state: Dictionary, assets: Dictionary = {}) -> Dictionary:
  var payload_metadata: Dictionary = _normalized_metadata(KIND_PROJECT, metadata)
  return {
    "kind": KIND_PROJECT,
    "format_version": FORMAT_VERSION,
    "title": payload_metadata.get("title", "未命名作品"),
    "author": payload_metadata.get("author", "未署名"),
    "version": payload_metadata.get("version", "0.1.0"),
    "description": payload_metadata.get("description", ""),
    "cover_path": payload_metadata.get("cover_path", ""),
    "story": story.duplicate(true),
    "editor": editor_state.duplicate(true),
    "assets": _normalize_asset_index(assets),
    "metadata": payload_metadata
  }


func build_game_package(metadata: Dictionary, story: Dictionary, assets: Dictionary = {}) -> Dictionary:
  var payload_metadata: Dictionary = _normalized_metadata(KIND_GAME, metadata)
  return {
    "kind": KIND_GAME,
    "format_version": FORMAT_VERSION,
    "title": payload_metadata.get("title", "未命名作品"),
    "author": payload_metadata.get("author", "未署名"),
    "version": payload_metadata.get("version", "0.1.0"),
    "description": payload_metadata.get("description", ""),
    "cover_path": payload_metadata.get("cover_path", ""),
    "story": story.duplicate(true),
    "assets": _normalize_asset_index(assets),
    "metadata": payload_metadata
  }


func write_package_file(path: String, payload: Dictionary) -> bool:
  var file := FileAccess.open(path, FileAccess.WRITE)
  if file == null:
    return false
  file.store_string(JSON.stringify(payload, "\t"))
  return true


func write_package_archive(path: String, payload: Dictionary) -> bool:
  var prepared := _prepare_archive_payload(payload)
  var writer := ZIPPacker.new()
  if writer.open(path) != OK:
    return false

  var manifest: Dictionary = prepared.get("payload", {})
  if writer.start_file("manifest.json") != OK:
    writer.close()
    return false
  if writer.write_file(JSON.stringify(manifest, "\t").to_utf8_buffer()) != OK:
    writer.close()
    return false
  writer.close_file()

  var files: Array = prepared.get("files", [])
  for file_info in files:
    if file_info is not Dictionary:
      continue
    var source_path := String(file_info.get("source", ""))
    var archive_path := String(file_info.get("archive", ""))
    if source_path.is_empty() or archive_path.is_empty() or not FileAccess.file_exists(source_path):
      continue
    if writer.start_file(archive_path) != OK:
      writer.close()
      return false
    var source_file := FileAccess.open(source_path, FileAccess.READ)
    if source_file == null:
      writer.close()
      return false
    if writer.write_file(source_file.get_buffer(source_file.get_length())) != OK:
      writer.close()
      return false
    writer.close_file()

  writer.close()
  return true


func save_runtime_slot(kind: String, entry_id: String, slot_index: int, data: Dictionary) -> bool:
  setup()
  if entry_id.is_empty() or slot_index < 1:
    return false

  var save_dir := _save_dir_for(kind, entry_id)
  _ensure_dir(save_dir)
  var payload := data.duplicate(true)
  payload["format_version"] = FORMAT_VERSION
  payload["slot_index"] = slot_index
  payload["saved_at"] = _timestamp()
  return _write_json_file_checked(save_dir.path_join("slot_%d.json" % slot_index), payload)


func load_runtime_slot(kind: String, entry_id: String, slot_index: int) -> Dictionary:
  if entry_id.is_empty() or slot_index < 1:
    return {}

  var path := _save_dir_for(kind, entry_id).path_join("slot_%d.json" % slot_index)
  return _read_json_file(path)


func list_runtime_slots(kind: String, entry_id: String, slot_count: int = 3) -> Array:
  var slots: Array = []
  for slot_index in range(1, slot_count + 1):
    var payload := load_runtime_slot(kind, entry_id, slot_index)
    if payload.is_empty():
      slots.append({
        "slot_index": slot_index,
        "exists": false
      })
    else:
      payload["slot_index"] = slot_index
      payload["exists"] = true
      slots.append(payload)
  return slots


func list_project_assets(entry_id: String, asset_type: String = "") -> Array:
  var index := _load_asset_index(entry_id)
  if asset_type.is_empty():
    var all_assets: Array = []
    for key in ASSET_BUCKETS:
      all_assets.append_array(index.get(key, []))
    return all_assets

  return index.get(_asset_bucket_for_type(asset_type), [])


func import_project_asset(entry_id: String, source_path: String, asset_type: String) -> Dictionary:
  setup()
  var project_dir := _project_dir(entry_id)
  if entry_id.is_empty() or not DirAccess.dir_exists_absolute(project_dir):
    return {
      "ok": false,
      "error": "工程不存在"
    }
  if not FileAccess.file_exists(source_path):
    return {
      "ok": false,
      "error": "素材文件不存在"
    }

  var bucket := _asset_bucket_for_type(asset_type)
  if bucket.is_empty():
    return {
      "ok": false,
      "error": "不支持的素材类型"
    }

  var target_dir := project_dir.path_join("assets").path_join(bucket)
  _ensure_dir(target_dir)
  var safe_name := _safe_filename(source_path.get_file())
  var target_path := target_dir.path_join(safe_name)
  var copied := DirAccess.copy_absolute(source_path, target_path)
  if copied != OK:
    return {
      "ok": false,
      "error": "素材复制失败"
    }

  var asset := {
    "id": _generate_id(_asset_id_prefix(asset_type)),
    "type": asset_type,
    "name": source_path.get_basename().get_file(),
    "source_file": source_path.get_file(),
    "path": target_path,
    "library_path": _human_asset_path(entry_id, bucket, safe_name),
    "imported_at": _timestamp()
  }
  var index := _load_asset_index(entry_id)
  var bucket_assets: Array = index.get(bucket, [])
  bucket_assets.append(asset)
  index[bucket] = bucket_assets
  _write_json_file(project_dir.path_join("assets/index.json"), _normalize_asset_index(index))

  return {
    "ok": true,
    "asset": asset
  }


func delete_project_asset(entry_id: String, asset_id: String, asset_type: String = "") -> Dictionary:
  setup()
  var project_dir := _project_dir(entry_id)
  if entry_id.is_empty() or not DirAccess.dir_exists_absolute(project_dir):
    return {
      "ok": false,
      "error": "工程不存在"
    }

  var index := _load_asset_index(entry_id)
  var buckets := [_asset_bucket_for_type(asset_type)] if not asset_type.is_empty() else ASSET_BUCKETS
  for bucket in buckets:
    if String(bucket).is_empty():
      continue
    var bucket_assets: Array = index.get(bucket, [])
    for i in range(bucket_assets.size()):
      var asset: Variant = bucket_assets[i]
      if asset is Dictionary and String(asset.get("id", "")) == asset_id:
        var path := String(asset.get("path", ""))
        if not path.is_empty() and FileAccess.file_exists(path):
          DirAccess.remove_absolute(path)
        bucket_assets.remove_at(i)
        index[bucket] = bucket_assets
        _write_json_file(project_dir.path_join("assets/index.json"), _normalize_asset_index(index))
        return {"ok": true}

  return {
    "ok": false,
    "error": "未找到要删除的素材"
  }


func import_project_cover(entry_id: String, source_path: String) -> Dictionary:
  setup()
  var project_dir := _project_dir(entry_id)
  if entry_id.is_empty() or not DirAccess.dir_exists_absolute(project_dir):
    return {
      "ok": false,
      "error": "工程不存在"
    }
  if not FileAccess.file_exists(source_path):
    return {
      "ok": false,
      "error": "封面文件不存在"
    }

  var target_dir := project_dir.path_join("assets/covers")
  _ensure_dir(target_dir)
  var safe_name := _safe_filename(source_path.get_file())
  var target_path := target_dir.path_join(safe_name)
  var copied := DirAccess.copy_absolute(source_path, target_path)
  if copied != OK:
    return {
      "ok": false,
      "error": "封面复制失败"
    }

  return {
    "ok": true,
    "path": target_path,
    "source_file": source_path.get_file()
  }


func delete_entry(kind: String, entry_id: String) -> bool:
  var target_dir := _dir_for_kind(kind).path_join(entry_id)
  if not DirAccess.dir_exists_absolute(target_dir):
    return false
  return _remove_dir_recursive(target_dir) == OK


func _default_story_graph() -> Dictionary:
  return {
    "entry_node_id": "start",
    "nodes": [
      {
        "id": "start",
        "type": "dialogue",
        "speaker": "旁白",
        "text": "欢迎来到 galagala，这里会成为你的第一个故事起点。",
        "next": "end"
      },
      {
        "id": "end",
        "type": "end",
        "title": "未命名结局"
      }
    ]
  }


func _empty_asset_index() -> Dictionary:
  return {
    "format_version": FORMAT_VERSION,
    "backgrounds": [],
    "characters": [],
    "expressions": [],
    "cgs": [],
    "references": [],
    "bgm": [],
    "voices": [],
    "sfx": [],
    "ui": [],
    "videos": []
  }


func _build_metadata(kind: String, entry_id: String, title: String, author: String) -> Dictionary:
  var now := _timestamp()
  return {
    "format_version": FORMAT_VERSION,
    "kind": kind,
    "id": entry_id,
    "title": title,
    "author": author,
    "version": "0.1.0",
    "description": "由 galagala 创建的本地作品条目。",
    "created_at": now,
    "updated_at": now
  }


func _normalized_metadata(kind: String, metadata: Dictionary) -> Dictionary:
  var result: Dictionary = metadata.duplicate(true)
  result["kind"] = kind
  result["format_version"] = FORMAT_VERSION
  if String(result.get("title", "")).is_empty():
    result["title"] = "未命名作品"
  if String(result.get("author", "")).is_empty():
    result["author"] = "未署名"
  if String(result.get("version", "")).is_empty():
    result["version"] = "0.1.0"
  if not result.has("updated_at"):
    result["updated_at"] = _timestamp()
  if not result.has("created_at"):
    result["created_at"] = result["updated_at"]
  if not result.has("cover_path"):
    result["cover_path"] = ""
  return result


func _normalize_asset_index(assets: Dictionary) -> Dictionary:
  var result := _empty_asset_index()
  for key in ASSET_BUCKETS:
    var value: Variant = assets.get(key, [])
    result[key] = value if value is Array else []
  return result


func _load_asset_index(entry_id: String) -> Dictionary:
  var path := _project_dir(entry_id).path_join("assets/index.json")
  var index := _read_json_file(path)
  return _normalize_asset_index(index)


func _read_package_payload(source_path: String) -> Dictionary:
  var archive_reader := ZIPReader.new()
  if archive_reader.open(source_path) == OK:
    if not archive_reader.file_exists("manifest.json"):
      archive_reader.close()
      return {
        "ok": false,
        "error": "导入包缺少 manifest.json"
      }

    var manifest_text := archive_reader.read_file("manifest.json").get_string_from_utf8()
    var manifest = JSON.parse_string(manifest_text)
    if manifest is not Dictionary:
      archive_reader.close()
      return {
        "ok": false,
        "error": "manifest.json 不是有效 JSON"
      }

    return {
      "ok": true,
      "payload": manifest,
      "is_archive": true,
      "reader": archive_reader
    }

  var payload := _read_json_file(source_path)
  if payload.is_empty():
    return {
      "ok": false,
      "error": "无法读取导入包"
    }

  return {
    "ok": true,
    "payload": payload,
    "is_archive": false
  }


func _prepare_archive_payload(payload: Dictionary) -> Dictionary:
  var archive_payload := payload.duplicate(true)
  var source_assets := _normalize_asset_index(archive_payload.get("assets", {}))
  var archive_assets := _empty_asset_index()
  var path_map: Dictionary = {}
  var used_paths: Dictionary = {}
  var files: Array = []

  for bucket in ASSET_BUCKETS:
    var archive_entries: Array = []
    var entries: Array = source_assets.get(bucket, [])
    for raw_asset in entries:
      if raw_asset is not Dictionary:
        continue
      var asset: Dictionary = raw_asset.duplicate(true)
      var source_path := String(asset.get("path", ""))
      if not source_path.is_empty() and FileAccess.file_exists(source_path):
        var archive_path := _asset_archive_path(bucket, source_path.get_file(), used_paths)
        files.append({
          "source": source_path,
          "archive": archive_path
        })
        path_map[source_path] = archive_path
        asset["path"] = archive_path
        asset["package_path"] = archive_path
        asset["library_path"] = archive_path
      archive_entries.append(asset)
    archive_assets[bucket] = archive_entries

  var cover_path := _payload_cover_path(archive_payload)
  if not cover_path.is_empty() and FileAccess.file_exists(cover_path):
    var cover_archive_path := _asset_archive_path("covers", cover_path.get_file(), used_paths)
    files.append({
      "source": cover_path,
      "archive": cover_archive_path
    })
    path_map[cover_path] = cover_archive_path
    archive_payload["cover_path"] = cover_archive_path
    var payload_metadata: Dictionary = archive_payload.get("metadata", {})
    payload_metadata["cover_path"] = cover_archive_path
    archive_payload["metadata"] = payload_metadata

  archive_payload["assets"] = archive_assets
  archive_payload["story"] = _rewrite_story_asset_paths(
    archive_payload.get("story", _default_story_graph()),
    path_map
  )
  archive_payload["package_format"] = "galagala-archive"
  archive_payload["package_version"] = 1
  archive_payload["packed_at"] = _timestamp()
  return {
    "payload": archive_payload,
    "files": files
  }


func _asset_archive_path(bucket: String, file_name: String, used_paths: Dictionary) -> String:
  var safe_name := _safe_filename(file_name)
  var base_name := safe_name.get_basename()
  var extension := safe_name.get_extension()
  var candidate := "assets/%s/%s" % [bucket, safe_name]
  var index := 2
  while used_paths.has(candidate):
    var numbered_name := "%s_%d" % [base_name, index]
    if not extension.is_empty():
      numbered_name = "%s.%s" % [numbered_name, extension]
    candidate = "assets/%s/%s" % [bucket, numbered_name]
    index += 1
  used_paths[candidate] = true
  return candidate


func _payload_cover_path(payload: Dictionary) -> String:
  var cover_path := String(payload.get("cover_path", ""))
  if cover_path.is_empty():
    var payload_metadata: Variant = payload.get("metadata", {})
    if payload_metadata is Dictionary:
      cover_path = String(payload_metadata.get("cover_path", ""))
  return cover_path


func _copy_package_assets(entry_dir: String, package_assets: Dictionary) -> Dictionary:
  var imported_assets := _empty_asset_index()
  var path_map: Dictionary = {}
  for bucket in ASSET_BUCKETS:
    var entries: Array = package_assets.get(bucket, [])
    var copied_entries: Array = []
    _ensure_dir(entry_dir.path_join("assets").path_join(bucket))
    for raw_asset in entries:
      if raw_asset is not Dictionary:
        continue
      var asset: Dictionary = raw_asset.duplicate(true)
      var source_path := String(asset.get("path", ""))
      if source_path.is_empty() or not FileAccess.file_exists(source_path):
        copied_entries.append(asset)
        continue

      var file_name := _safe_filename(source_path.get_file())
      var target_path := entry_dir.path_join("assets").path_join(bucket).path_join(file_name)
      if DirAccess.copy_absolute(source_path, target_path) == OK:
        path_map[source_path] = target_path
        asset["path"] = target_path
        asset["library_path"] = target_path
      copied_entries.append(asset)
    imported_assets[bucket] = copied_entries
  return {
    "assets": imported_assets,
    "path_map": path_map
  }


func _copy_package_cover(entry_dir: String, payload: Dictionary) -> Dictionary:
  var source_path := _payload_cover_path(payload)
  if source_path.is_empty() or not FileAccess.file_exists(source_path):
    return {"ok": false}

  var target_dir := entry_dir.path_join("assets/covers")
  _ensure_dir(target_dir)
  var target_path := target_dir.path_join(_safe_filename(source_path.get_file()))
  if DirAccess.copy_absolute(source_path, target_path) != OK:
    return {"ok": false}

  return {
    "ok": true,
    "path": target_path
  }


func _extract_archive_assets(reader: ZIPReader, entry_dir: String, package_assets: Dictionary) -> Dictionary:
  var imported_assets := _empty_asset_index()
  var path_map: Dictionary = {}
  for bucket in ASSET_BUCKETS:
    var entries: Array = package_assets.get(bucket, [])
    var copied_entries: Array = []
    _ensure_dir(entry_dir.path_join("assets").path_join(bucket))
    for raw_asset in entries:
      if raw_asset is not Dictionary:
        continue
      var asset: Dictionary = raw_asset.duplicate(true)
      var archive_path := String(asset.get("package_path", asset.get("path", "")))
      if not _is_safe_archive_asset_path(archive_path, bucket) or not reader.file_exists(archive_path):
        copied_entries.append(asset)
        continue

      var file_name := _safe_filename(archive_path.get_file())
      var target_path := entry_dir.path_join("assets").path_join(bucket).path_join(file_name)
      var target_file := FileAccess.open(target_path, FileAccess.WRITE)
      if target_file != null:
        target_file.store_buffer(reader.read_file(archive_path))
        path_map[archive_path] = target_path
        asset["path"] = target_path
        asset["library_path"] = target_path
      copied_entries.append(asset)
    imported_assets[bucket] = copied_entries
  return {
    "assets": imported_assets,
    "path_map": path_map
  }


func _extract_archive_cover(reader: ZIPReader, entry_dir: String, payload: Dictionary) -> Dictionary:
  var archive_path := _payload_cover_path(payload)
  if archive_path.is_empty() or not _is_safe_archive_asset_path(archive_path, "covers") or not reader.file_exists(archive_path):
    return {"ok": false}

  var target_dir := entry_dir.path_join("assets/covers")
  _ensure_dir(target_dir)
  var target_path := target_dir.path_join(_safe_filename(archive_path.get_file()))
  var target_file := FileAccess.open(target_path, FileAccess.WRITE)
  if target_file == null:
    return {"ok": false}
  target_file.store_buffer(reader.read_file(archive_path))
  return {
    "ok": true,
    "path": target_path
  }


func _is_safe_archive_asset_path(archive_path: String, bucket: String) -> bool:
  var normalized := archive_path.replace("\\", "/")
  if normalized != archive_path:
    return false
  if normalized.begins_with("/") or normalized.contains(".."):
    return false
  return normalized.begins_with("assets/%s/" % bucket)


func _rewrite_story_asset_paths(story_value: Variant, path_map: Dictionary) -> Dictionary:
  var story: Dictionary = story_value.duplicate(true) if story_value is Dictionary else _default_story_graph()
  var nodes_value: Variant = story.get("nodes", [])
  if nodes_value is not Array:
    return story

  var nodes: Array = nodes_value
  for node in nodes:
    if node is Dictionary:
      var current_path := String(node.get("path", ""))
      if path_map.has(current_path):
        node["path"] = path_map[current_path]
  story["nodes"] = nodes
  return story


func _dir_for_kind(kind: String) -> String:
  return CREATIONS_DIR if kind == KIND_PROJECT else GAMES_DIR


func _metadata_filename(kind: String) -> String:
  return "project.json" if kind == KIND_PROJECT else "game.json"


func _project_dir(entry_id: String) -> String:
  return CREATIONS_DIR.path_join(entry_id)


func _asset_bucket_for_type(asset_type: String) -> String:
  match asset_type:
    "background":
      return "backgrounds"
    "character":
      return "characters"
    "expression":
      return "expressions"
    "cg":
      return "cgs"
    "reference":
      return "references"
    "bgm":
      return "bgm"
    "voice":
      return "voices"
    "sfx":
      return "sfx"
    "ui":
      return "ui"
    "video":
      return "videos"
    _:
      return ""


func _asset_id_prefix(asset_type: String) -> String:
  match asset_type:
    "background":
      return "asset_bg"
    "character":
      return "asset_char"
    "expression":
      return "asset_exp"
    "cg":
      return "asset_cg"
    "reference":
      return "asset_ref"
    "bgm":
      return "asset_bgm"
    "voice":
      return "asset_voice"
    "sfx":
      return "asset_sfx"
    "ui":
      return "asset_ui"
    "video":
      return "asset_video"
    _:
      return "asset"


func _human_asset_path(entry_id: String, bucket: String, file_name: String) -> String:
  return "user://library/creations/%s/assets/%s/%s" % [entry_id, bucket, file_name]


func _save_dir_for(kind: String, entry_id: String) -> String:
  return _dir_for_kind(kind).path_join(entry_id).path_join("saves")


func _ensure_project_dirs(project_dir: String) -> void:
  _ensure_dir(project_dir)
  _ensure_dir(project_dir.path_join("story"))
  _ensure_dir(project_dir.path_join("assets"))
  _ensure_dir(project_dir.path_join("assets/covers"))
  for bucket in ASSET_BUCKETS:
    _ensure_dir(project_dir.path_join("assets").path_join(bucket))
  _ensure_dir(project_dir.path_join("meta"))
  _ensure_dir(project_dir.path_join("saves"))


func _generate_id(prefix: String) -> String:
  var timestamp := int(Time.get_unix_time_from_system())
  var suffix := rng.randi_range(1000, 9999)
  return "%s_%d_%d" % [prefix, timestamp, suffix]


func _safe_filename(text: String) -> String:
  var value := text.strip_edges()
  if value.is_empty():
    value = "asset"
  for invalid in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
    value = value.replace(invalid, "_")
  return value


func _timestamp() -> String:
  return "%s %s" % [Time.get_date_string_from_system(), Time.get_time_string_from_system()]


func _human_library_path(kind: String, entry_id: String) -> String:
  var branch := "creations" if kind == KIND_PROJECT else "games"
  return "user://library/%s/%s" % [branch, entry_id]


func _write_json_file(path: String, data: Variant) -> void:
  var file := FileAccess.open(path, FileAccess.WRITE)
  if file == null:
    push_error("Failed to write file: %s" % path)
    return
  file.store_string(JSON.stringify(data, "\t"))


func _write_json_file_checked(path: String, data: Variant) -> bool:
  var file := FileAccess.open(path, FileAccess.WRITE)
  if file == null:
    return false
  file.store_string(JSON.stringify(data, "\t"))
  return true


func _read_json_file(path: String) -> Dictionary:
  if not FileAccess.file_exists(path):
    return {}
  var text := FileAccess.get_file_as_string(path)
  var parsed = JSON.parse_string(text)
  return parsed if parsed is Dictionary else {}


func _ensure_dir(path: String) -> void:
  if not DirAccess.dir_exists_absolute(path):
    DirAccess.make_dir_recursive_absolute(path)


func _remove_dir_recursive(path: String) -> int:
  var dir := DirAccess.open(path)
  if dir == null:
    return ERR_CANT_OPEN

  dir.list_dir_begin()
  var name := dir.get_next()
  while name != "":
    if name != "." and name != "..":
      var child_path := path.path_join(name)
      if dir.current_is_dir():
        var result := _remove_dir_recursive(child_path)
        if result != OK:
          dir.list_dir_end()
          return result
      else:
        var file_result := DirAccess.remove_absolute(child_path)
        if file_result != OK:
          dir.list_dir_end()
          return file_result
    name = dir.get_next()
  dir.list_dir_end()

  return DirAccess.remove_absolute(path)
