extends AutoworkTest

var _manager: Object = null
var _registry: Object = null
var _coordinator: Object = null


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
	ProjectSettings.set_setting("blazium/assettags/strict_paths", false)
	ProjectSettings.set_setting("blazium/assettags/strict_tags", false)
	_clean_storage()
	_manager = ClassDB.instantiate("AssetTagManager")
	_registry = ClassDB.instantiate("AssetTagRegistry")
	_coordinator = ClassDB.instantiate("AssetTagCoordinator")
	assert_not_null(_manager)
	assert_not_null(_registry)
	assert_not_null(_coordinator)


func _after_each() -> void:
	if _coordinator != null and is_instance_valid(_coordinator):
		_coordinator.free()
		_coordinator = null
	if _registry != null and is_instance_valid(_registry):
		_registry.free()
		_registry = null
	if _manager != null and is_instance_valid(_manager):
		_manager.free()
		_manager = null
	_clean_storage()


func _after_all() -> void:
	_clean_storage()


func test_class_registration() -> void:
	assert_true(ClassDB.class_exists("AssetTagCoordinator"), "AssetTagCoordinator class should exist")
	assert_true(ClassDB.can_instantiate("AssetTagCoordinator"), "AssetTagCoordinator should be instantiable")


func test_add_and_update_tag_comment() -> void:
	assert_eq(_coordinator.add_tag("coord.item", "Initial comment"), OK, "Coordinator add_tag should succeed")
	assert_true(_manager.has_tag_in_dictionary("coord.item"), "Added tag should be in manager dictionary")
	assert_eq(_manager.get_tag_info("coord.item").get("comment", ""), "Initial comment")

	assert_eq(_coordinator.update_tag_comment("coord.item", "Revised comment"), OK, "update_tag_comment should succeed")
	assert_eq(_manager.get_tag_info("coord.item").get("comment", ""), "Revised comment")
	assert_eq(_coordinator.update_tag_comment("coord.missing", "X"), ERR_DOES_NOT_EXIST, "Updating missing tag should fail")


func test_rename_tag_updates_dictionary_and_registry() -> void:
	assert_eq(_coordinator.add_tag("world.biome.desert", "Arid"), OK)
	assert_eq(_registry.set_tags_for_asset("res://maps/dunes.tscn", PackedStringArray(["world.biome.desert"])), OK)
	assert_eq(_registry.set_tags_for_asset("res://maps/oasis.tscn", PackedStringArray(["world.biome.desert"])), OK)

	var res: Dictionary = _coordinator.rename_tag_result("world.biome", "world.region")
	assert_true(res.get("ok", false), "rename_tag_result should succeed")
	assert_eq(res.get("affected_assets", -1), 2, "rename_tag_result should report 2 affected assets")

	assert_true(_manager.has_tag_in_dictionary("world.region.desert"), "Dictionary should contain renamed descendant")
	assert_eq(_registry.get_tags_for_asset("res://maps/dunes.tscn"), PackedStringArray(["world.region.desert"]), "Registry asset 1 should be remapped")
	assert_eq(_registry.get_tags_for_asset("res://maps/oasis.tscn"), PackedStringArray(["world.region.desert"]), "Registry asset 2 should be remapped")
	assert_eq(_registry.find_assets_by_tag("world.region", true).size(), 2, "Reverse lookup should find remapped assets")

	# Direct rename_tag wrapper also works.
	assert_eq(_coordinator.rename_tag("world.region.desert", "world.region.sand"), OK)
	assert_eq(_registry.get_tags_for_asset("res://maps/dunes.tscn"), PackedStringArray(["world.region.sand"]))


func test_remove_tag_strips_from_dictionary_and_registry() -> void:
	assert_eq(_coordinator.add_tag("temp.obsolete"), OK)
	assert_eq(_coordinator.add_tag("temp.keep"), OK)
	assert_eq(_registry.set_tags_for_asset("res://assets/a.gd", PackedStringArray(["temp.obsolete", "temp.keep"])), OK)
	assert_eq(_registry.set_tags_for_asset("res://assets/b.gd", PackedStringArray(["temp.obsolete"])), OK)

	var res: Dictionary = _coordinator.remove_tag_result("temp.obsolete")
	assert_true(res.get("ok", false), "remove_tag_result should succeed")
	assert_eq(res.get("affected_assets", -1), 2, "remove_tag_result should report 2 affected assets")

	assert_false(_manager.has_tag_in_dictionary("temp.obsolete"), "Removed tag should be gone from dictionary")
	assert_eq(_registry.get_tags_for_asset("res://assets/a.gd"), PackedStringArray(["temp.keep"]), "Other tags on asset a should remain")
	assert_eq(_registry.get_tags_for_asset("res://assets/b.gd"), PackedStringArray(), "Asset b should have no remaining tags")

	# Direct remove_tag wrapper.
	assert_eq(_coordinator.remove_tag("temp.keep"), OK)
	assert_false(_manager.has_tag_in_dictionary("temp.keep"))


func test_error_results_for_invalid_mutations() -> void:
	var missing_rename: Dictionary = _coordinator.rename_tag_result("nope.a", "nope.b")
	assert_false(missing_rename.get("ok", true), "Renaming missing tag should return ok=false")
	assert_eq(missing_rename.get("error_code", OK), ERR_DOES_NOT_EXIST)

	var missing_remove: Dictionary = _coordinator.remove_tag_result("nope.a")
	assert_false(missing_remove.get("ok", true), "Removing missing tag should return ok=false")
	assert_eq(missing_remove.get("error_code", OK), ERR_DOES_NOT_EXIST)

	assert_eq(_coordinator.add_tag("valid.one"), OK)
	assert_eq(_coordinator.rename_tag("valid.one", "bad..target"), ERR_INVALID_PARAMETER, "Invalid rename target should fail")


func test_transactions_and_undo_last_change() -> void:
	assert_eq(_coordinator.add_tag("undo.alpha", "Alpha"), OK)
	assert_eq(_registry.set_tags_for_asset("res://undo_test.gd", PackedStringArray(["undo.alpha"])), OK)

	# Rename inside coordinated transaction, then undo it.
	assert_eq(_coordinator.rename_tag("undo.alpha", "undo.beta"), OK)
	assert_true(_coordinator.can_undo(), "can_undo should be true after committed coordinator mutation")
	assert_eq(_registry.get_tags_for_asset("res://undo_test.gd"), PackedStringArray(["undo.beta"]))

	assert_eq(_coordinator.undo_last_change(), OK, "undo_last_change should restore previous state")
	assert_true(_manager.has_tag_in_dictionary("undo.alpha"), "Original tag should be restored in dictionary")
	assert_eq(_registry.get_tags_for_asset("res://undo_test.gd"), PackedStringArray(["undo.alpha"]), "Original tag should be restored in registry")

	# Explicit begin_transaction / abort_transaction rolls back.
	assert_eq(_coordinator.begin_transaction(), OK, "begin_transaction should succeed")
	assert_eq(_manager.add_tag("tx.aborted"), OK)
	_coordinator.abort_transaction()
	assert_false(_manager.has_tag_in_dictionary("tx.aborted"), "Aborted transaction should not persist tag")

	# Explicit begin_transaction / commit_transaction persists.
	assert_eq(_coordinator.begin_transaction(), OK)
	assert_eq(_manager.add_tag("tx.committed"), OK)
	assert_eq(_coordinator.commit_transaction(), OK)
	assert_true(_manager.has_tag_in_dictionary("tx.committed"), "Committed transaction should keep tag")


func test_non_singleton_guard() -> void:
	var second: Object = ClassDB.instantiate("AssetTagCoordinator")
	assert_not_null(second)
	assert_eq(second.add_tag("guard.test"), ERR_UNCONFIGURED, "Non-singleton add_tag should return ERR_UNCONFIGURED")
	assert_eq(second.rename_tag("a", "b"), ERR_UNCONFIGURED, "Non-singleton rename_tag should return ERR_UNCONFIGURED")
	assert_eq(second.remove_tag("a"), ERR_UNCONFIGURED, "Non-singleton remove_tag should return ERR_UNCONFIGURED")
	assert_eq(second.begin_transaction(), ERR_UNCONFIGURED, "Non-singleton begin_transaction should return ERR_UNCONFIGURED")
	assert_eq(second.commit_transaction(), ERR_UNCONFIGURED, "Non-singleton commit_transaction should return ERR_UNCONFIGURED")
	assert_eq(second.undo_last_change(), ERR_UNCONFIGURED, "Non-singleton undo_last_change should return ERR_UNCONFIGURED")
	second.free()
