extends AutoworkTest

var _manager: Object = null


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


func _clean_storage() -> void:
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium/asset_tags"))
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium"))


func _before_each() -> void:
	_clean_storage()
	_manager = ClassDB.instantiate("AssetTagManager")
	assert_not_null(_manager, "AssetTagManager should instantiate")


func _after_each() -> void:
	if _manager != null and is_instance_valid(_manager):
		_manager.free()
		_manager = null
	_clean_storage()


func _after_all() -> void:
	_clean_storage()


func test_class_registration_and_signals() -> void:
	assert_true(ClassDB.class_exists("AssetTagManager"), "AssetTagManager class should exist")
	assert_true(ClassDB.can_instantiate("AssetTagManager"), "AssetTagManager should be instantiable")
	assert_has_signal(_manager, "tag_dictionary_changed", "AssetTagManager should expose tag_dictionary_changed signal")
	assert_has_signal(_manager, "redirects_changed", "AssetTagManager should expose redirects_changed signal")


func test_add_tag_hierarchy_and_metadata() -> void:
	watch_signals(_manager)
	var err: int = _manager.add_tag("env.forest.pine", "Conifer trees", "designer")
	assert_eq(err, OK, "Adding hierarchical tag should succeed")
	assert_signal_emitted(_manager, "tag_dictionary_changed", "add_tag should emit tag_dictionary_changed")

	# Auto-created ancestor tags should exist.
	assert_true(_manager.has_tag_in_dictionary("env"), "Root ancestor 'env' should be auto-created")
	assert_true(_manager.has_tag_in_dictionary("env.forest"), "Intermediate ancestor 'env.forest' should be auto-created")
	assert_true(_manager.has_tag_in_dictionary("env.forest.pine"), "Leaf tag should exist")

	var roots: PackedStringArray = _manager.list_tags("")
	assert_eq(roots, PackedStringArray(["env"]), "Root tags should list only top-level tag")

	var env_children: PackedStringArray = _manager.list_tags("env")
	assert_eq(env_children, PackedStringArray(["env.forest"]), "Direct children of 'env' should be listed")

	var forest_children: PackedStringArray = _manager.list_tags("env.forest")
	assert_eq(forest_children, PackedStringArray(["env.forest.pine"]), "Direct children of 'env.forest' should be listed")

	var all_tags: PackedStringArray = _manager.list_all_tags()
	assert_eq(all_tags, PackedStringArray(["env", "env.forest", "env.forest.pine"]), "list_all_tags should return sorted tags")

	var info: Dictionary = _manager.get_tag_info("env.forest.pine")
	assert_true(info.get("ok", false), "get_tag_info should succeed for existing tag")
	assert_eq(info.get("tag", ""), "env.forest.pine", "tag field should match")
	assert_eq(info.get("comment", ""), "Conifer trees", "comment field should match")
	assert_eq(info.get("source", ""), "designer", "source field should match")

	var parent_info: Dictionary = _manager.get_tag_info("env.forest")
	assert_true(parent_info.get("ok", false), "Parent tag info should succeed")
	assert_eq(parent_info.get("children", PackedStringArray()), PackedStringArray(["env.forest.pine"]), "Parent info should include children")


func test_add_tag_invalid_and_duplicate_errors() -> void:
	assert_eq(_manager.add_tag(""), ERR_INVALID_PARAMETER, "Empty tag should be rejected")
	assert_eq(_manager.add_tag(".leading"), ERR_INVALID_PARAMETER, "Leading dot should be rejected")
	assert_eq(_manager.add_tag("trailing."), ERR_INVALID_PARAMETER, "Trailing dot should be rejected")
	assert_eq(_manager.add_tag("double..dot"), ERR_INVALID_PARAMETER, "Double dot should be rejected")
	assert_eq(_manager.add_tag("bad space"), ERR_INVALID_PARAMETER, "Spaces should be rejected")
	assert_eq(_manager.add_tag("bad-hyphen"), ERR_INVALID_PARAMETER, "Hyphens should be rejected")
	assert_eq(_manager.add_tag("bad/slash"), ERR_INVALID_PARAMETER, "Slashes should be rejected")

	assert_eq(_manager.add_tag("valid_tag_01"), OK, "Alphanumeric + underscore tag should succeed")
	assert_eq(_manager.add_tag("valid_tag_01"), ERR_ALREADY_EXISTS, "Duplicate tag should return ERR_ALREADY_EXISTS")

	var missing_info: Dictionary = _manager.get_tag_info("does.not.exist")
	assert_false(missing_info.get("ok", true), "Missing tag info should have ok=false")
	assert_has(missing_info, "error", "Missing tag info should include error message")


func test_update_tag_comment() -> void:
	assert_eq(_manager.add_tag("audio.sfx", "Initial"), OK)
	watch_signals(_manager)
	assert_eq(_manager.update_tag_comment("audio.sfx", "Updated SFX comment"), OK, "Updating existing tag comment should succeed")
	assert_signal_emitted(_manager, "tag_dictionary_changed", "update_tag_comment should emit tag_dictionary_changed")

	var info: Dictionary = _manager.get_tag_info("audio.sfx")
	assert_eq(info.get("comment", ""), "Updated SFX comment", "Comment should be updated")
	assert_eq(_manager.update_tag_comment("audio.missing", "Nope"), ERR_DOES_NOT_EXIST, "Updating missing tag should return ERR_DOES_NOT_EXIST")


func test_rename_tag_subtree_and_redirects() -> void:
	assert_eq(_manager.add_tag("prop.furniture.chair", "Chair"), OK)
	assert_eq(_manager.add_tag("prop.furniture.table", "Table"), OK)

	watch_signals(_manager)
	var err: int = _manager.rename_tag("prop.furniture", "prop.decor")
	assert_eq(err, OK, "Renaming subtree tag should succeed")
	assert_signal_emitted(_manager, "tag_dictionary_changed", "rename_tag should emit tag_dictionary_changed")
	assert_signal_emitted(_manager, "redirects_changed", "rename_tag should emit redirects_changed")

	assert_true(_manager.has_tag_in_dictionary("prop.decor"), "New parent tag should exist")
	assert_true(_manager.has_tag_in_dictionary("prop.decor.chair"), "Renamed child chair should exist")
	assert_true(_manager.has_tag_in_dictionary("prop.decor.table"), "Renamed child table should exist")
	assert_eq(_manager.resolve_tag_alias("prop.furniture"), "prop.decor", "Old name should redirect to new name")
	assert_true(_manager.has_tag_in_dictionary("prop.furniture"), "has_tag_in_dictionary should resolve alias")

	# Self-rename is a no-op returning OK.
	assert_eq(_manager.rename_tag("prop.decor", "prop.decor"), OK, "Self-rename should return OK")

	# Error cases.
	assert_eq(_manager.rename_tag("missing.tag", "other.tag"), ERR_DOES_NOT_EXIST, "Renaming missing tag should fail")
	assert_eq(_manager.rename_tag("prop.decor", "invalid..name"), ERR_INVALID_PARAMETER, "Renaming to invalid name should fail")
	assert_eq(_manager.add_tag("prop.other"), OK)
	assert_eq(_manager.rename_tag("prop.decor", "prop.other"), ERR_ALREADY_EXISTS, "Renaming to existing tag should fail")


func test_remove_tag_subtree() -> void:
	assert_eq(_manager.add_tag("vfx.fire.ember"), OK)
	assert_eq(_manager.add_tag("vfx.fire.smoke"), OK)
	assert_eq(_manager.add_tag("vfx.water"), OK)

	watch_signals(_manager)
	assert_eq(_manager.remove_tag("vfx.fire"), OK, "Removing parent tag should succeed")
	assert_signal_emitted(_manager, "tag_dictionary_changed", "remove_tag should emit tag_dictionary_changed")

	assert_false(_manager.has_tag_in_dictionary("vfx.fire"), "Removed tag should no longer exist")
	assert_false(_manager.has_tag_in_dictionary("vfx.fire.ember"), "Descendant ember should be removed")
	assert_false(_manager.has_tag_in_dictionary("vfx.fire.smoke"), "Descendant smoke should be removed")
	assert_true(_manager.has_tag_in_dictionary("vfx.water"), "Sibling tag should remain")
	assert_true(_manager.has_tag_in_dictionary("vfx"), "Parent root tag should remain")

	assert_eq(_manager.remove_tag("vfx.missing"), ERR_DOES_NOT_EXIST, "Removing missing tag should fail")


func test_hierarchy_matching_and_container_queries() -> void:
	assert_eq(_manager.add_tag("char.enemy.boss"), OK)
	assert_eq(_manager.add_tag("char.npc"), OK)
	assert_eq(_manager.add_tag("combat.melee"), OK)

	assert_true(_manager.matches_tag("char.enemy.boss", "char.enemy.boss"), "Exact match should be true")
	assert_true(_manager.matches_tag("char.enemy.boss", "char.enemy"), "Child should match parent query")
	assert_true(_manager.matches_tag("char.enemy.boss", "char"), "Grandchild should match root query")
	assert_false(_manager.matches_tag("char.enemy", "char.enemy.boss"), "Parent should not match deeper child query")
	assert_false(_manager.matches_tag("char.enemy_alt", "char.enemy"), "Prefix without dot boundary must not match")

	var container := PackedStringArray(["char.enemy.boss", "combat.melee"])
	assert_true(_manager.container_has_tag(container, "char"), "Container should match ancestor tag")
	assert_true(_manager.container_has_tag(container, "char.enemy.boss"), "Container should match exact tag")
	assert_false(_manager.container_has_tag(container, "char.npc"), "Container should not match unrelated sibling")

	assert_true(_manager.container_has_any(container, PackedStringArray(["char.npc", "combat"])), "container_has_any should match when one tag matches")
	assert_false(_manager.container_has_any(container, PackedStringArray(["char.npc", "audio"])), "container_has_any should be false when none match")
	assert_false(_manager.container_has_any(container, PackedStringArray()), "container_has_any on empty query should be false")

	assert_true(_manager.container_has_all(container, PackedStringArray(["char.enemy", "combat.melee"])), "container_has_all should be true when all match")
	assert_false(_manager.container_has_all(container, PackedStringArray(["char.enemy", "char.npc"])), "container_has_all should be false when any is missing")
	assert_true(_manager.container_has_all(container, PackedStringArray()), "container_has_all on empty query should be true")


func test_batch_commit_and_abort_and_persistence() -> void:
	assert_eq(_manager.add_tag("base.tag", "Persisted"), OK)

	# Batch commit defers signal until outermost commit_batch.
	watch_signals(_manager)
	_manager.begin_batch()
	_manager.begin_batch()
	assert_eq(_manager.add_tag("batch.one", "First"), OK)
	assert_eq(_manager.add_tag("batch.two", "Second"), OK)
	assert_eq(_manager.commit_batch(true), OK, "Inner commit_batch should return OK")
	assert_signal_not_emitted(_manager, "tag_dictionary_changed", "Signal should not fire on inner batch commit")
	assert_eq(_manager.commit_batch(true), OK, "Outer commit_batch should return OK")
	assert_signal_emit_count(_manager, "tag_dictionary_changed", 1, "Signal should fire once on outer commit_batch")

	# Abort batch reloads persisted state, discarding uncommitted mutations.
	_manager.begin_batch()
	assert_eq(_manager.add_tag("ephemeral.tag", "Should be rolled back"), OK)
	assert_true(_manager.has_tag_in_dictionary("ephemeral.tag"), "Uncommitted tag visible in memory before abort")
	_manager.abort_batch()
	assert_false(_manager.has_tag_in_dictionary("ephemeral.tag"), "Uncommitted tag should be discarded after abort_batch")
	assert_true(_manager.has_tag_in_dictionary("batch.one"), "Previously committed tag should survive abort_batch")

	# Explicit save + reload round-trip on a fresh singleton instance.
	assert_eq(_manager.save(), OK, "Explicit save should succeed")
	_manager.free()
	_manager = ClassDB.instantiate("AssetTagManager")
	assert_eq(_manager.load(), OK, "Loading persisted dictionary on fresh instance should succeed")
	assert_true(_manager.has_tag_in_dictionary("base.tag"), "base.tag should persist across reload")
	assert_true(_manager.has_tag_in_dictionary("batch.one"), "batch.one should persist across reload")
	assert_eq(_manager.get_tag_info("batch.two").get("comment", ""), "Second", "Comments should persist across reload")


func test_non_singleton_guard() -> void:
	var second: Object = ClassDB.instantiate("AssetTagManager")
	assert_not_null(second, "Second AssetTagManager can be instantiated")
	assert_eq(second.load(), ERR_UNCONFIGURED, "Non-singleton load should return ERR_UNCONFIGURED")
	assert_eq(second.save(), ERR_UNCONFIGURED, "Non-singleton save should return ERR_UNCONFIGURED")
	second.free()
