# assettags_module_tests

Autowork test suite for the Blazium `assettags` module.

## Supported Engine Branches

- blazium-dev, blazium_4.8

## Coverage

| Test File | Covered Classes | Key Areas Tested |
| --- | --- | --- |
| `tests/test_asset_tag_manager.gd` | `AssetTagManager` | Tag CRUD, automatic hierarchy ancestors, comments/metadata, subtree rename & redirect alias resolution, container queries (`matches_tag`, `container_has_tag/any/all`), nested batching & abort rollback, disk persistence round-trip, signals, invalid names, non-singleton guard |
| `tests/test_asset_tag_registry.gd` | `AssetTagRegistry` | Per-asset tag set/add/remove/dedup, `strict_tags` & `strict_paths` settings, `find_assets_by_tag`, `search_assets` (AND/OR, `path_glob`, `path_regex`), `asset_matches_tag_filter`, `get_unused_tags`, `rename_asset_path`, batching/abort/cancel, `prune_removed_paths`, `rescan`, persistence round-trip, signals, non-singleton guard |
| `tests/test_asset_tag_coordinator.gd` | `AssetTagCoordinator` | Coordinated `add_tag`, `update_tag_comment`, `rename_tag` / `rename_tag_result`, `remove_tag` / `remove_tag_result`, dictionary+registry atomic updates, explicit transactions (`begin_transaction`, `commit_transaction`, `abort_transaction`), `can_undo` & `undo_last_change`, error paths, non-singleton guard |
| `tests/test_asset_tag_runtime_and_plugins.gd` | `AssetTagRuntime`, `AssetTagsEditorPlugin`, `AssetTagsContextMenuPlugin` | Runtime cache reads (`read_tags_for_asset`, `invalidate_cache`, `notify_sidecar_dirty`), export sidecar baking (`bake_tags_for_export`, `read_tags_for_export_bake`), editor plugin & context menu plugin registration/instantiation |

## Running Locally

```bash
blazium --headless --editor --path . -s run_tests.gd
```

With JUnit output:

```bash
blazium --headless --editor --path . -s run_tests.gd --aw-junit=results/junit.xml
```
