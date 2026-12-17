extends AutoworkTest

var _manager: Object = null


func _before_each() -> void:
	_manager = ClassDB.instantiate("AssetTagManager")
	assert_not_null(_manager, "AssetTagManager should instantiate")


func _after_each() -> void:
	if _manager != null and is_instance_valid(_manager):
		_manager.free()
		_manager = null


func test_class_registration_and_signals() -> void:
	assert_true(ClassDB.class_exists("AssetTagManager"), "AssetTagManager class should exist")
	assert_true(ClassDB.can_instantiate("AssetTagManager"), "AssetTagManager should be instantiable")
	assert_has_signal(_manager, "tag_dictionary_changed", "AssetTagManager should expose tag_dictionary_changed signal")
	assert_has_signal(_manager, "redirects_changed", "AssetTagManager should expose redirects_changed signal")


func test_invalid_tag_names_and_missing_queries() -> void:
	assert_eq(_manager.add_tag(""), ERR_INVALID_PARAMETER, "Empty tag should be rejected")
	assert_eq(_manager.add_tag(".leading"), ERR_INVALID_PARAMETER, "Leading dot should be rejected")
	assert_eq(_manager.add_tag("trailing."), ERR_INVALID_PARAMETER, "Trailing dot should be rejected")
	assert_eq(_manager.add_tag("double..dot"), ERR_INVALID_PARAMETER, "Double dot should be rejected")
	assert_eq(_manager.add_tag("bad space"), ERR_INVALID_PARAMETER, "Spaces should be rejected")
	assert_eq(_manager.add_tag("bad-hyphen"), ERR_INVALID_PARAMETER, "Hyphens should be rejected")
	assert_eq(_manager.add_tag("bad/slash"), ERR_INVALID_PARAMETER, "Slashes should be rejected")

	assert_eq(_manager.update_tag_comment("audio.missing", "Nope"), ERR_DOES_NOT_EXIST, "Updating missing tag should return ERR_DOES_NOT_EXIST")
	assert_eq(_manager.rename_tag("missing.tag", "other.tag"), ERR_DOES_NOT_EXIST, "Renaming missing tag should fail")
	assert_eq(_manager.remove_tag("vfx.missing"), ERR_DOES_NOT_EXIST, "Removing missing tag should fail")

	assert_false(_manager.has_tag_in_dictionary("does.not.exist"), "Missing tag should not exist")
	assert_eq(_manager.list_tags(""), PackedStringArray(), "Fresh non-singleton manager should list no root tags")
	assert_eq(_manager.list_all_tags(), PackedStringArray(), "Fresh non-singleton manager should list no tags")
	assert_eq(_manager.resolve_tag_alias("unmapped.tag"), "unmapped.tag", "Unmapped alias should resolve to itself")

	var missing_info: Dictionary = _manager.get_tag_info("does.not.exist")
	assert_false(missing_info.get("ok", true), "Missing tag info should have ok=false")
	assert_has(missing_info, "error", "Missing tag info should include error message")


func test_hierarchy_matching_and_container_queries() -> void:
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


func test_non_singleton_persistence_guard() -> void:
	# Editor init already owns the module singleton, so secondary instances reject disk persistence.
	assert_eq(_manager.load(), ERR_UNCONFIGURED, "Non-singleton load should return ERR_UNCONFIGURED")
	assert_eq(_manager.save(), ERR_UNCONFIGURED, "Non-singleton save should return ERR_UNCONFIGURED")
	assert_eq(_manager.add_tag("valid_tag_01"), ERR_UNCONFIGURED, "Non-singleton add_tag persistence should return ERR_UNCONFIGURED")
