extends AutoworkTest

var _manager: Object = null
var _registry: Object = null
var _tmp_dir_res: String = "res://.test_tmp_assettags_registry"


func _remove_dir_recursive(abs_path: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_path):
		return
	var dir := DirAccess.open(abs_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child := abs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_dir_recursive(child)
			else:
				DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_path)


func _clean_storage_and_tmp() -> void:
	_remove_dir_recursive(ProjectSettings.globalize_path(_tmp_dir_res))
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium/asset_tags"))
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium"))


func _touch_temp_asset(rel_name: String) -> String:
	var abs_dir := ProjectSettings.globalize_path(_tmp_dir_res)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var res_path := _tmp_dir_res.path_join(rel_name)
	var f := FileAccess.open(res_path, FileAccess.WRITE)
	if f != null:
		f.store_string("# temp test asset\n")
		f.close()
	return res_path


func _before_each() -> void:
	ProjectSettings.set_setting("blazium/assettags/strict_paths", false)
	ProjectSettings.set_setting("blazium/assettags/strict_tags", false)
	_clean_storage_and_tmp()
	_manager = ClassDB.instantiate("AssetTagManager")
	_registry = ClassDB.instantiate("AssetTagRegistry")
	assert_not_null(_manager, "AssetTagManager should instantiate")
	assert_not_null(_registry, "AssetTagRegistry should instantiate")


func _after_each() -> void:
	ProjectSettings.set_setting("blazium/assettags/strict_paths", false)
	ProjectSettings.set_setting("blazium/assettags/strict_tags", false)
	if _registry != null and is_instance_valid(_registry):
		_registry.free()
		_registry = null
	if _manager != null and is_instance_valid(_manager):
		_manager.free()
		_manager = null
	_clean_storage_and_tmp()


func _after_all() -> void:
	_clean_storage_and_tmp()


func test_class_registration_and_signals() -> void:
	assert_true(ClassDB.class_exists("AssetTagRegistry"), "AssetTagRegistry class should exist")
	assert_true(ClassDB.can_instantiate("AssetTagRegistry"), "AssetTagRegistry should be instantiable")
	assert_has_signal(_registry, "asset_tags_changed", "Should expose asset_tags_changed signal")
	assert_has_signal(_registry, "asset_tags_batch_changed", "Should expose asset_tags_batch_changed signal")
	assert_has_signal(_registry, "index_reloaded", "Should expose index_reloaded signal")


func test_set_add_remove_and_dedup_tags() -> void:
	var path := "res://assets/hero.tscn"
	watch_signals(_registry)

	var err: int = _registry.set_tags_for_asset(path, PackedStringArray(["char.hero", "combat.melee", "char.hero", ""]))
	assert_eq(err, OK, "set_tags_for_asset should succeed")
	assert_signal_emitted(_registry, "asset_tags_batch_changed", "set_tags_for_asset opens/commits batch and emits asset_tags_batch_changed")

	var tags: PackedStringArray = _registry.get_tags_for_asset(path)
	assert_eq(tags, PackedStringArray(["char.hero", "combat.melee"]), "Tags should be deduplicated, non-empty, and sorted")
	assert_true(_manager.has_tag_in_dictionary("char.hero"), "Non-strict mode should auto-add unknown tags to dictionary")

	assert_eq(_registry.add_tags_to_asset(path, PackedStringArray(["audio.voice", "char.hero"])), OK, "add_tags_to_asset should merge tags")
	assert_eq(_registry.get_tags_for_asset(path), PackedStringArray(["audio.voice", "char.hero", "combat.melee"]))

	assert_eq(_registry.remove_tags_from_asset(path, PackedStringArray(["combat.melee"])), OK, "remove_tags_from_asset should remove specified tag")
	assert_eq(_registry.get_tags_for_asset(path), PackedStringArray(["audio.voice", "char.hero"]))

	# Clearing all tags removes path from indexed paths.
	assert_eq(_registry.set_tags_for_asset(path, PackedStringArray()), OK, "Setting empty tags should clear entry")
	assert_eq(_registry.get_tags_for_asset(path), PackedStringArray(), "Cleared asset should have no tags")
	assert_does_not_have(Array(_registry.get_indexed_paths()), path, "Cleared asset should leave indexed paths")


func test_invalid_paths_and_strict_settings() -> void:
	assert_eq(_registry.set_tags_for_asset("", PackedStringArray(["a"])), ERR_INVALID_PARAMETER, "Empty path must fail")
	assert_eq(_registry.set_tags_for_asset("res://", PackedStringArray(["a"])), ERR_INVALID_PARAMETER, "Bare res:// must fail")
	assert_eq(_registry.set_tags_for_asset("user://outside.gd", PackedStringArray(["a"])), ERR_INVALID_PARAMETER, "Non-res:// path must fail")

	# Strict tags rejects unknown dictionary tags.
	ProjectSettings.set_setting("blazium/assettags/strict_tags", true)
	assert_eq(_registry.set_tags_for_asset("res://strict_a.gd", PackedStringArray(["unregistered.tag"])), ERR_INVALID_PARAMETER, "strict_tags should reject unknown tag")
	assert_eq(_manager.add_tag("registered.tag"), OK)
	assert_eq(_registry.set_tags_for_asset("res://strict_a.gd", PackedStringArray(["registered.tag"])), OK, "strict_tags should allow registered tag")
	ProjectSettings.set_setting("blazium/assettags/strict_tags", false)

	# Strict paths rejects non-existent files on disk.
	ProjectSettings.set_setting("blazium/assettags/strict_paths", true)
	assert_eq(_registry.set_tags_for_asset("res://definitely_missing_12345.gd", PackedStringArray(["registered.tag"])), ERR_DOES_NOT_EXIST, "strict_paths should reject missing file")
	var real_path := _touch_temp_asset("strict_exists.gd")
	assert_eq(_registry.set_tags_for_asset(real_path, PackedStringArray(["registered.tag"])), OK, "strict_paths should allow existing file")


func test_find_assets_search_and_filter_matching() -> void:
	assert_eq(_registry.set_tags_for_asset("res://env/trees/pine.tscn", PackedStringArray(["env.forest.pine", "lod.high"])), OK)
	assert_eq(_registry.set_tags_for_asset("res://env/trees/oak.tscn", PackedStringArray(["env.forest.oak", "lod.low"])), OK)
	assert_eq(_registry.set_tags_for_asset("res://chars/hero.tscn", PackedStringArray(["char.hero", "lod.high"])), OK)

	# Hierarchical parent matching in find_assets_by_tag.
	var forest_assets: PackedStringArray = _registry.find_assets_by_tag("env.forest", true)
	assert_eq(forest_assets, PackedStringArray(["res://env/trees/oak.tscn", "res://env/trees/pine.tscn"]), "Parent query should match descendant tags")

	var pine_exact: PackedStringArray = _registry.find_assets_by_tag("env.forest.pine", false)
	assert_eq(pine_exact, PackedStringArray(["res://env/trees/pine.tscn"]), "Exact tag match should return pine")

	# search_assets with require_all=true (AND) and require_all=false (OR).
	var and_res: Dictionary = _registry.search_assets(PackedStringArray(["env.forest", "lod.high"]), "", "", "", true)
	assert_true(and_res.get("ok", false), "AND search should succeed")
	assert_eq(and_res.get("count", -1), 1, "AND search should find 1 asset")
	var and_assets: Array = and_res.get("assets", [])
	assert_eq(and_assets[0].get("path", ""), "res://env/trees/pine.tscn", "AND search should return pine")

	var or_res: Dictionary = _registry.search_assets(PackedStringArray(["env.forest.oak", "char.hero"]), "", "", "", false)
	assert_true(or_res.get("ok", false), "OR search should succeed")
	assert_eq(or_res.get("count", -1), 2, "OR search should find 2 assets")

	# path_glob filter.
	var glob_res: Dictionary = _registry.search_assets(PackedStringArray(["lod.high"]), "", "res://env/*", "", true)
	assert_true(glob_res.get("ok", false))
	assert_eq(glob_res.get("count", -1), 1, "path_glob should filter to res://env/*")

	# path_regex filter.
	var regex_res: Dictionary = _registry.search_assets(PackedStringArray(), "", "", "oak\\.tscn$", true)
	assert_true(regex_res.get("ok", false))
	assert_eq(regex_res.get("count", -1), 1, "path_regex should match oak.tscn")

	# asset_matches_tag_filter.
	assert_true(_registry.asset_matches_tag_filter("res://env/trees/pine.tscn", PackedStringArray(["env", "lod.high"]), true), "require_all=true should match ancestor + exact")
	assert_false(_registry.asset_matches_tag_filter("res://env/trees/pine.tscn", PackedStringArray(["env", "char.hero"]), true), "require_all=true should fail if any tag missing")
	assert_true(_registry.asset_matches_tag_filter("res://env/trees/pine.tscn", PackedStringArray(["env", "char.hero"]), false), "require_all=false should succeed if any tag matches")
	assert_true(_registry.asset_matches_tag_filter("res://env/trees/pine.tscn", PackedStringArray(), true), "Empty filter tokens should return true")
	assert_false(_registry.asset_matches_tag_filter("res://not_indexed.tscn", PackedStringArray(["env"]), true), "Unindexed path should return false")


func test_unused_tags_and_rename_asset_path() -> void:
	assert_eq(_manager.add_tag("used.child"), OK)
	assert_eq(_manager.add_tag("unused.orphan"), OK)
	assert_eq(_registry.set_tags_for_asset("res://old_loc/model.glb", PackedStringArray(["used.child"])), OK)

	var unused: PackedStringArray = _registry.get_unused_tags()
	assert_has(Array(unused), "unused.orphan", "Unused tag should appear in get_unused_tags")
	assert_does_not_have(Array(unused), "used.child", "Directly used tag must not appear as unused")
	assert_does_not_have(Array(unused), "used", "Ancestor of used tag must not appear as unused")

	assert_true(_registry.rename_asset_path("res://old_loc/model.glb", "res://new_loc/model.glb"), "rename_asset_path should return true for indexed asset")
	assert_eq(_registry.get_tags_for_asset("res://old_loc/model.glb"), PackedStringArray(), "Old path should have no tags")
	assert_eq(_registry.get_tags_for_asset("res://new_loc/model.glb"), PackedStringArray(["used.child"]), "New path should inherit tags")
	assert_eq(_registry.find_assets_by_tag("used.child", true), PackedStringArray(["res://new_loc/model.glb"]), "Reverse lookup should reflect renamed path")
	assert_false(_registry.rename_asset_path("res://never_existed.glb", "res://dest.glb"), "Renaming unindexed path should return false")


func test_batching_abort_and_persistence() -> void:
	watch_signals(_registry)
	_registry.begin_batch()
	assert_eq(_registry.set_tags_for_asset("res://batch/a.gd", PackedStringArray(["tag.a"])), OK)
	assert_eq(_registry.set_tags_for_asset("res://batch/b.gd", PackedStringArray(["tag.b"])), OK)
	assert_eq(_registry.rescan(), ERR_BUSY, "rescan during an open batch should return ERR_BUSY")
	assert_eq(_registry.commit_batch(), OK, "commit_batch should succeed")
	assert_signal_emitted(_registry, "asset_tags_batch_changed", "Batch commit should emit asset_tags_batch_changed")

	# Abort batch discards changes.
	_registry.begin_batch()
	assert_eq(_registry.set_tags_for_asset("res://batch/c.gd", PackedStringArray(["tag.c"])), OK)
	_registry.abort_batch()
	assert_eq(_registry.get_tags_for_asset("res://batch/c.gd"), PackedStringArray(), "Aborted batch asset should not persist")

	# cancel_opened_batch also safely rolls back nested batches.
	_registry.begin_batch()
	_registry.begin_batch()
	_registry.cancel_opened_batch()
	assert_eq(_registry.save(), OK, "Explicit save should succeed after cancel_opened_batch")

	# Reload on fresh registry instance.
	_registry.free()
	_registry = ClassDB.instantiate("AssetTagRegistry")
	assert_eq(_registry.load(), OK, "Reloading index on fresh registry should succeed")
	assert_eq(_registry.get_tags_for_asset("res://batch/a.gd"), PackedStringArray(["tag.a"]), "Persisted tags should reload")
	assert_eq(_registry.get_tags_for_asset("res://batch/b.gd"), PackedStringArray(["tag.b"]), "Persisted tags should reload")


func test_prune_removed_paths_and_rescan() -> void:
	var keep_path := _touch_temp_asset("keep_me.gd")
	var del_path := _touch_temp_asset("delete_me.gd")
	assert_eq(_registry.set_tags_for_asset(keep_path, PackedStringArray(["prune.keep"])), OK)
	assert_eq(_registry.set_tags_for_asset(del_path, PackedStringArray(["prune.gone"])), OK)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(del_path))
	_registry.prune_removed_paths()

	assert_eq(_registry.get_tags_for_asset(keep_path), PackedStringArray(["prune.keep"]), "Existing file should remain indexed after prune")
	assert_eq(_registry.get_tags_for_asset(del_path), PackedStringArray(), "Deleted file should be pruned from index")

	watch_signals(_registry)
	assert_eq(_registry.rescan(), OK, "rescan should succeed when idle")
	assert_signal_emitted(_registry, "index_reloaded", "rescan should emit index_reloaded")


func test_non_singleton_guard() -> void:
	var second: Object = ClassDB.instantiate("AssetTagRegistry")
	assert_not_null(second)
	assert_eq(second.load(), ERR_UNCONFIGURED, "Non-singleton load should return ERR_UNCONFIGURED")
	assert_eq(second.rescan(), ERR_UNCONFIGURED, "Non-singleton rescan should return ERR_UNCONFIGURED")
	second.free()
