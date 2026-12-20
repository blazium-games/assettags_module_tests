# assettags_module_tests

<p align="center"><img src=".github/readme/card.png" width="100%" alt="Asset Tags module tests for Blazium Engine"></p>

**Asset Tags:** Tag scenes, textures and other files in the editor, then query those tags from tools and at runtime.

Main classes: `AssetTagManager`, `AssetTagRegistry`, `AssetTagRuntime`.

## Watch it run

<a href="https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-assettags-walkthrough.mp4"><img src=".github/readme/results.png" width="100%" alt="The Asset Tags tests running on Blazium 0.9.83"></a>

Recorded on 2026-12-19 with the released Blazium 0.9.83 editor for Windows (Godot 4.8 line): **13 tests, 103 checks, none failing.** [Watch the walkthrough](https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-assettags-walkthrough.mp4) (28 s). It shows the test files, the code of one test and the real run, with nothing typed by hand.

Run the same tests yourself from this folder. The [Blazium CLI](https://blazium.app/download/cli) downloads the exact editor version and gives you its path, so you test on the same build as the recording:

```bash
blazium-cli install 0.9.83
"$(blazium-cli editors path 0.9.83)" --headless --editor --path . -s run_tests.gd
```

In PowerShell:

```powershell
blazium-cli install 0.9.83
& (blazium-cli editors path 0.9.83) --headless --editor --path . -s run_tests.gd
```

To try another build, install it by version number (`blazium-cli install <version>`) and pass that number to `editors path`. `blazium-cli editors` lists what you have installed.

`--editor` is needed because the module registers editor-only classes.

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
