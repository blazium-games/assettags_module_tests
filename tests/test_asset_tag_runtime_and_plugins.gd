extends AutoworkTest

var _export_dir_user: String = "user://test_assettags_export_bake"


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


func _clean_all() -> void:
	_remove_dir_recursive(ProjectSettings.globalize_path(_export_dir_user))
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium/asset_tags"))
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium"))
	if ClassDB.class_exists("AssetTagRuntime"):
		AssetTagRuntime.invalidate_cache()


func _write_index_json(data: Dictionary) -> void:
	var abs_dir := ProjectSettings.globalize_path("res://.blazium/asset_tags")
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var f := FileAccess.open("res://.blazium/asset_tags/asset_index.json", FileAccess.WRITE)
	assert_not_null(f, "Should be able to write asset_index.json fixture")
	f.store_string(JSON.stringify(data))
	f.close()


func _before_each() -> void:
	_clean_all()


func _after_each() -> void:
	_clean_all()


func _after_all() -> void:
	_clean_all()


func test_runtime_class_and_cache_read() -> void:
	assert_true(ClassDB.class_exists("AssetTagRuntime"), "AssetTagRuntime should be registered")
	_write_index_json({
		"res://runtime/player.tscn": ["actor.player", "combat.ranged"],
	})

	AssetTagRuntime.invalidate_cache()
	var tags: PackedStringArray = AssetTagRuntime.read_tags_for_asset("res://runtime/player.tscn")
	assert_eq(tags, PackedStringArray(["actor.player", "combat.ranged"]), "AssetTagRuntime should read persisted tags")

	# Missing asset returns empty array.
	assert_eq(AssetTagRuntime.read_tags_for_asset("res://runtime/missing.tscn"), PackedStringArray())

	# Cache invalidation & sidecar dirty notification after index update.
	_write_index_json({
		"res://runtime/player.tscn": ["actor.player", "combat.ranged", "ui.hud"],
	})
	AssetTagRuntime.notify_sidecar_dirty()
	AssetTagRuntime.invalidate_cache()
	var updated: PackedStringArray = AssetTagRuntime.read_tags_for_asset("res://runtime/player.tscn")
	assert_eq(updated, PackedStringArray(["actor.player", "combat.ranged", "ui.hud"]), "invalidate_cache should refresh runtime cache")


func test_runtime_export_bake_roundtrip() -> void:
	_write_index_json({
		"res://export/sword.glb": ["item.weapon", "rarity.epic"],
	})
	AssetTagRuntime.invalidate_cache()

	var abs_export_dir := ProjectSettings.globalize_path(_export_dir_user)
	DirAccess.make_dir_recursive_absolute(abs_export_dir)

	var err: int = AssetTagRuntime.bake_tags_for_export(abs_export_dir)
	assert_eq(err, OK, "bake_tags_for_export should succeed")

	var baked: PackedStringArray = AssetTagRuntime.read_tags_for_export_bake(abs_export_dir, "res://export/sword.glb")
	assert_eq(baked, PackedStringArray(["item.weapon", "rarity.epic"]), "read_tags_for_export_bake should return baked tags")

	# Empty/missing arguments return empty PackedStringArray safely.
	assert_eq(AssetTagRuntime.read_tags_for_export_bake("", "res://export/sword.glb"), PackedStringArray())
	assert_eq(AssetTagRuntime.read_tags_for_export_bake(abs_export_dir, ""), PackedStringArray())
	assert_eq(AssetTagRuntime.read_tags_for_export_bake(abs_export_dir, "res://export/unknown.glb"), PackedStringArray())


func test_editor_plugin_classes_registered() -> void:
	assert_true(ClassDB.class_exists("AssetTagsEditorPlugin"), "AssetTagsEditorPlugin should be registered")
	assert_true(ClassDB.is_parent_class("AssetTagsEditorPlugin", "EditorPlugin"), "AssetTagsEditorPlugin should inherit EditorPlugin")
	assert_true(ClassDB.can_instantiate("AssetTagsEditorPlugin"), "AssetTagsEditorPlugin should be instantiable")

	var plugin: Object = ClassDB.instantiate("AssetTagsEditorPlugin")
	assert_not_null(plugin)
	plugin.free()

	assert_true(ClassDB.class_exists("AssetTagsContextMenuPlugin"), "AssetTagsContextMenuPlugin should be registered")
	assert_true(ClassDB.is_parent_class("AssetTagsContextMenuPlugin", "EditorContextMenuPlugin"), "AssetTagsContextMenuPlugin should inherit EditorContextMenuPlugin")
	assert_true(ClassDB.can_instantiate("AssetTagsContextMenuPlugin"), "AssetTagsContextMenuPlugin should be instantiable")

	var ctx_plugin = ClassDB.instantiate("AssetTagsContextMenuPlugin")
	assert_not_null(ctx_plugin)
	assert_true(ctx_plugin is RefCounted, "EditorContextMenuPlugin is RefCounted")
