extends AutoworkTest

var _registry: Object = null


func _before_each() -> void:
	_registry = ClassDB.instantiate("AssetTagRegistry")
	assert_not_null(_registry, "AssetTagRegistry should instantiate")


func _after_each() -> void:
	if _registry != null and is_instance_valid(_registry):
		_registry.free()
		_registry = null


func test_class_registration_and_signals() -> void:
	assert_true(ClassDB.class_exists("AssetTagRegistry"), "AssetTagRegistry class should exist")
	assert_true(ClassDB.can_instantiate("AssetTagRegistry"), "AssetTagRegistry should be instantiable")
	assert_has_signal(_registry, "asset_tags_changed", "Should expose asset_tags_changed signal")
	assert_has_signal(_registry, "asset_tags_batch_changed", "Should expose asset_tags_batch_changed signal")
	assert_has_signal(_registry, "index_reloaded", "Should expose index_reloaded signal")


func test_read_queries_on_empty_registry() -> void:
	assert_eq(_registry.get_tags_for_asset("res://assets/missing.tscn"), PackedStringArray(), "Missing asset should return empty tags")
	assert_eq(_registry.get_indexed_paths(), PackedStringArray(), "Fresh non-singleton registry starts with no indexed paths")
	assert_eq(_registry.find_assets_by_tag("env.forest", true), PackedStringArray(), "find_assets_by_tag on empty registry returns empty array")

	var search_res: Dictionary = _registry.search_assets(PackedStringArray(["env.forest"]), "", "", "", true)
	assert_true(search_res.get("ok", false), "search_assets on empty registry should return ok=true")
	assert_eq(search_res.get("count", -1), 0, "search_assets count should be 0 on empty registry")

	assert_false(_registry.asset_matches_tag_filter("res://not_indexed.tscn", PackedStringArray(["env"]), true), "Unindexed path should not match tag filter")
	assert_false(_registry.rename_asset_path("res://never_existed.glb", "res://dest.glb"), "Renaming unindexed path should return false")


func test_invalid_path_validation() -> void:
	assert_eq(_registry.set_tags_for_asset("", PackedStringArray(["a"])), ERR_INVALID_PARAMETER, "Empty path must fail")
	assert_eq(_registry.set_tags_for_asset("res://", PackedStringArray(["a"])), ERR_INVALID_PARAMETER, "Bare res:// must fail")
	assert_eq(_registry.set_tags_for_asset("user://outside.gd", PackedStringArray(["a"])), ERR_INVALID_PARAMETER, "Non-res:// path must fail")


func test_non_singleton_guard() -> void:
	# Editor init already owns the module singleton, so additional instances reject persistence mutations.
	assert_eq(_registry.load(), ERR_UNCONFIGURED, "Non-singleton load should return ERR_UNCONFIGURED")
	assert_eq(_registry.save(), ERR_UNCONFIGURED, "Non-singleton save should return ERR_UNCONFIGURED")
	assert_eq(_registry.rescan(), ERR_UNCONFIGURED, "Non-singleton rescan should return ERR_UNCONFIGURED")
