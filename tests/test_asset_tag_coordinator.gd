extends AutoworkTest

var _coordinator: Object = null


func _before_each() -> void:
	_coordinator = ClassDB.instantiate("AssetTagCoordinator")
	assert_not_null(_coordinator, "AssetTagCoordinator should instantiate")


func _after_each() -> void:
	if _coordinator != null and is_instance_valid(_coordinator):
		_coordinator.free()
		_coordinator = null


func test_class_registration_and_methods() -> void:
	assert_true(ClassDB.class_exists("AssetTagCoordinator"), "AssetTagCoordinator class should exist")
	assert_true(ClassDB.can_instantiate("AssetTagCoordinator"), "AssetTagCoordinator should be instantiable")
	assert_has_method(_coordinator, "add_tag")
	assert_has_method(_coordinator, "rename_tag")
	assert_has_method(_coordinator, "remove_tag")
	assert_has_method(_coordinator, "begin_transaction")
	assert_has_method(_coordinator, "commit_transaction")
	assert_has_method(_coordinator, "abort_transaction")
	assert_has_method(_coordinator, "undo_last_change")
	assert_has_method(_coordinator, "can_undo")


func test_non_singleton_ownership_guards() -> void:
	# Editor init already owns the module singleton, so secondary instances enforce ERR_UNCONFIGURED.
	assert_false(_coordinator.can_undo(), "Fresh non-singleton coordinator should have can_undo=false")
	assert_eq(_coordinator.add_tag("coord.guard", "Guard test"), ERR_UNCONFIGURED, "Non-singleton add_tag must return ERR_UNCONFIGURED")
	assert_eq(_coordinator.rename_tag("coord.a", "coord.b"), ERR_UNCONFIGURED, "Non-singleton rename_tag must return ERR_UNCONFIGURED")
	assert_eq(_coordinator.remove_tag("coord.a"), ERR_UNCONFIGURED, "Non-singleton remove_tag must return ERR_UNCONFIGURED")
	assert_eq(_coordinator.begin_transaction(), ERR_UNCONFIGURED, "Non-singleton begin_transaction must return ERR_UNCONFIGURED")
	assert_eq(_coordinator.commit_transaction(), ERR_UNCONFIGURED, "Non-singleton commit_transaction must return ERR_UNCONFIGURED")
	assert_eq(_coordinator.undo_last_change(), ERR_UNCONFIGURED, "Non-singleton undo_last_change must return ERR_UNCONFIGURED")
