## GF-08: re-render this host's own registries through the deployed generators.
extends Node

func _ready() -> void:
	var tags: Array[StringName] = GameplayTagGenerator.tags_in_file()
	var redirects: Dictionary[StringName, StringName] = GameplayTagGenerator.redirects_in_file()
	var restricted: Dictionary[StringName, StringName] = GameplayTagGenerator.restricted_in_file()
	var comments: Dictionary[StringName, String] = GameplayTagGenerator.comments_in_file()
	var bindings: Dictionary[StringName, String] = GameplayCueGenerator.bindings_in_file()
	var overrides: Array[StringName] = GameplayCueGenerator.overrides_in_file()
	var handlers: Dictionary[StringName, String] = GameplayCueGenerator.handlers_in_file()
	var tag_ok: bool = GameplayTagGenerator.generate_tags_file(tags)
	var cue_ok: bool = GDScriptSource.write(
		GASEngineProjectSettings.get_generated_cue_script_path(),
		GameplayCueGenerator.render_source(bindings, overrides, handlers)
	)
	var passed: bool = tag_ok and cue_ok and not tags.is_empty()
	passed = passed and tags == GameplayTagGenerator.tags_in_file()
	passed = passed and redirects == GameplayTagGenerator.redirects_in_file()
	passed = passed and restricted == GameplayTagGenerator.restricted_in_file()
	passed = passed and comments == GameplayTagGenerator.comments_in_file()
	passed = passed and bindings == GameplayCueGenerator.bindings_in_file()
	passed = passed and overrides == GameplayCueGenerator.overrides_in_file()
	passed = passed and handlers == GameplayCueGenerator.handlers_in_file()
	print("GF08_REGISTRY_RESULT: %s tags=%d bindings=%d handlers=%d" % [
		"PASS" if passed else "FAIL", tags.size(), bindings.size(), handlers.size()
	])
	get_tree().quit(0 if passed else 1)
