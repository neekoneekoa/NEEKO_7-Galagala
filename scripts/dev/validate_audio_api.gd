extends SceneTree

const REQUIRED_AUDIO_LOADERS := {
  "AudioStreamOggVorbis": "load_from_file",
  "AudioStreamMP3": "load_from_file",
  "AudioStreamWAV": "load_from_file",
}


func _initialize() -> void:
  var failed := false
  for loader_class in REQUIRED_AUDIO_LOADERS.keys():
    var method_name: String = REQUIRED_AUDIO_LOADERS[loader_class]
    if not ClassDB.class_exists(loader_class) or not ClassDB.class_has_method(loader_class, method_name):
      push_error("Missing audio loader: %s.%s" % [loader_class, method_name])
      failed = true
  quit(1 if failed else 0)
