# Custom changes to this fork

This is a fork of Material Maker (https://github.com/RodZill4/material-maker, MIT license, Copyright (c) 2018-present Rodolphe Suescun and contributors; see `LICENSE.md`). Everything not listed here is unmodified upstream code.

- **Base:** upstream tag `1.8` (Godot 4.7.2, `config/features` 4.7).
- **Branch holding our changes:** `dragon-custom`. Remote `upstream` = the official repository, `origin` = our fork.
- **Rule:** every difference from upstream gets an entry below (what, why, where, how it was checked), so a merge conflict can be resolved by reading this file.

## Changes

### C1. Command-line export waits for the rendering device (crash fix)
- **File:** `parse_args.gd`, in `_ready`, export branch.
- **Problem:** `mm_renderer` (autoload `multi_renderer.gd`) creates its `RenderingDevice` on a separate thread in `initialize_rendering_thread()`, and nothing waits for it. The app's splash screen gives it time; the command-line entry loads the graph on the first frame, so the first buffer node compiles its compute shader with `mm_renderer.rendering_device == null` (`pipeline.gd: do_compile_shader`, "Cannot call method 'shader_compile_spirv_from_source' on a null value"). The editor build logs that and continues; the release build crashes with an access violation (0xC0000005), so `material_maker --export-material ...` never worked on the affected machine.
- **Change:** `while mm_renderer.rendering_device == null: await get_tree().process_frame` before any graph is loaded.
- **Checked:** headless export of the bundled `bricks.ptex` and of several graphs: exit code 0, no script error, correct images.

### C2. Command-line export keeps each Export node's own size
- **File:** `parse_args.gd`, `image_size` default.
- **Problem:** the default `image_size` was 2048 and was passed to every Export node, overriding their own sizes in command-line mode (the app passes 0).
- **Change:** default 0 (each node and the Material node use their own size, as in the app). `--size N` still overrides.

### C3. Export node: optional exact Width and Height
- **File:** `addons/material_maker/engine/nodes/gen_export.gd`.
- **Problem:** the node renders `Vector2i(size, size)` with `size` a power-of-two exponent, so it cannot write non-square or non-power-of-two images.
- **Change:** new optional parameters `custom_width` and `custom_height` (float, 0 to 16384, default 0). When both are above 0 they replace `Size`; otherwise behaviour is unchanged. New helpers `get_custom_size()` and `get_render_size(override_size)`; `export_material()` uses them; `$resolution` in the file name becomes `WxH` for custom sizes. Old graphs load and export as before (the parameters are absent or 0).
- **Checked:** a 384 x 64 export and a 256 x 1 RGBA export (alpha preserved), compared pixel for pixel with the same images produced by other means: identical.

### C4. Export node waits for buffer nodes to be rendered (command line)
- **File:** `addons/material_maker/engine/nodes/gen_export.gd`, in `export_material`.
- **Problem:** the Material node waits for the render queue (`mm_deps.get_render_queue_size()`) before writing its textures; the Export node did not. On the command line the graph is freshly loaded, so Export nodes downstream of buffer nodes (blur, normal map, anything buffered) read empty buffers: flat normal maps and washed-out colours, while the Material node's own files in the same run were correct.
- **Change:** the same wait loop as the Material node, before rendering the source.
- **Checked:** headless export of a brick material: the Export nodes' Color and NormalGL now match the Material node's own albedo and normal, and match the earlier GUI export value for value range (R 89-205, normal R 1-251).

### C5. Export node writes nothing for an unconnected normal conversion
- **File:** `addons/material_maker/engine/nodes/gen_export.gd`, in `export_material`.
- **Problem:** a "Convert Normal Map" node with nothing connected still outputs a flat default normal, so an export part that converts normals (our `Export_Standard_v1`) always wrote a useless flat `_NormalGL` file, even for materials without a normal map.
- **Change:** if the Export node's source is a Convert Normal Map node whose own input is unconnected, nothing is written (same as any other unconnected export input).
- **Checked:** brick material with the normal input disconnected writes Color and Roughness only; with it connected, NormalGL is written as before.

### C6. Node parameter labels grow the node instead of being trimmed
- **File:** `material_maker/nodes/generic/generic.gd`, in `update_node` (the label column width) and a new constant `MAX_PARAM_LABEL_WIDTH`.
- **Problem:** the width of the parameter label column was capped at 100 px (`min(100, ...)`) and longer labels were then trimmed with "..." (e.g. "Bricks: Gap w..."), so nodes with long control names (our library parts) could not be read, and the node cannot be widened by hand.
- **Change:** the column width is the longest label's minimum size (its full text width), capped at `MAX_PARAM_LABEL_WIDTH` = 400 as a sanity limit. A node whose labels are short keeps its old width; a node with a long label grows to fit it. The trim-with-ellipsis stays as a fallback beyond 400 px.
- **Checked:** in the app (2026-12-02): a node with long parameter labels shows every label in full and widens to fit.

### C7. Section headers in a node's parameter list
- **Files:** `addons/material_maker/engine/nodes/gen_remote.gd` (`get_parameter_defs`, new `"section"` widget type) and `material_maker/nodes/generic/generic.gd` (`create_parameter_control`, `update_node`, `initialize_controls_from_generator`, `update_control_from_parameter`).
- **Problem:** a Parameters (remote) node could only expose controls, so a part with many settings (our Layout Select: general styling plus the shape settings of several layouts) was one long unorganised list.
- **Change:** a new remote widget type `"section"` (JSON: `{"name": "sec_x", "label": "Bricks", "type": "section"}`, no `linked_widgets`). It is exposed as a parameter of type `section` with default 0 and drawn as a header row: the label in an accent colour and a separator line where the value would be. It is not a parameter control (not in `controls`, not in the focus chain, no value handling). Without this change the stock app prints "Unsupported widget" and stops listing the parameters after the first section widget.
- **Checked:** headless export of a graph containing a part with sections is unchanged and correct; in the app (2026-12-02) the headers show as labelled separator rows with no value box.

### C8. Command-line export keeps its window off-screen
- **File:** `parse_args.gd` (`_hide_export_window`, called from `_enter_tree` and at the start of the export branch of `_ready`).
- **Problem:** a command-line export cannot run with `--headless` (it needs a rendering device), so the process shows its window: a 64 x 64 square in the middle of the main monitor during every export. Godot 4 has no `--no-window` option.
- **Change:** in export mode the window is moved to (-20000, -20000) and made unfocusable. The normal app start is not affected.
- **Checked:** listing the export process's visible windows during a run: the 64 x 64 window is at -20000,-20000; only the initial 1 x 1 transparent window is at the screen centre for the first moments. Export output unchanged (same files).

### C9. Boolean parameters in nodes are an On / Off segmented switch
- **Files:** new `material_maker/widgets/segmented_toggle/segmented_toggle.gd`; `material_maker/nodes/generic/generic.gd` (`create_parameter_control`, the `boolean` branch).
- **Problem:** a check box in a node's parameter list looked rough next to the grey sliders and did not read as a feature switch.
- **Change:** boolean parameters are drawn as a two-segment switch, "On" on the left and "Off" on the right, the active half filled, filling the value column. The control is still a `CheckBox` (same `toggled` signal and `button_pressed`), only its drawing is replaced, so all existing check-box handling keeps working. It is drawn with the `MM_NodeFloatEdit` style boxes, so it follows the theme. Applies to every boolean parameter shown in a node (also stock ones such as Normal Map's Buffer).
- **Checked:** rendered both states off-screen with the default theme (a small SceneTree script) and looked at the image; also rendered a real node (see C10). In the app: pending.

### C10. A section's first-row switch folds the section
- **File:** `material_maker/nodes/generic/generic.gd`, in `update_node` (`fold_groups`).
- **Problem:** settings of a switched-off feature still took up rows in the node.
- **Change:** when a boolean parameter is the first row after a section header (C7), the remaining rows of that section are hidden while it is off and the node shrinks; switching it on shows them again. Rows that carry an input or output port are never hidden. Booleans elsewhere do not fold anything.
- **Checked:** built the real node UI for a part with sections off-screen (SceneTree script with a stand-in GraphEdit) and rendered it with a feature on and off: the section's rows disappear and the node gets shorter. In the app: pending.

### C11. Parameters of a node in columns
- **Files:** `addons/material_maker/engine/nodes/gen_remote.gd` (`get_parameter_defs`, the `"section"` widget passes on `column`) and `material_maker/nodes/generic/generic.gd`, in `update_node` (`use_columns`, `column_starts`, the `Columns` row, output labels).
- **Problem:** a part with many parameters (80 in one node) became one very tall list with no overview.
- **Change:** a section widget (C7) may carry `"column": true`. If any section of a node does, the node is laid out in columns: the port rows stay on top on their own (inputs show their short description on the left, outputs on the right), and all parameter rows move into one wide row holding one column per marked section (a column runs until the next marked section, sections are never split, each column is as wide as its own longest label). The focus chain is rebuilt after the move. Nodes without a marked section are built exactly as before; the stock app ignores the key and shows one list.
- **Checked:** built the real node UI off-screen (SceneTree script with a stand-in GraphEdit) for a part with 4 columns and for a part without columns (unchanged size and look); headless export of the graph is pixel-identical. In the app: pending.

### C12. Buffer shader setup no longer rebuilds the globals string per uniform (speed)
- **File:** `addons/material_maker/engine/pipeline/compute_shader.gd` (`set_parameters_from_shadercode` gets an optional `globals_string`; `set_shader_from_shadercode_ext` builds it once and reuses it for the parameters and for `@GLOBALS`).
- **Problem:** `set_parameters_from_shadercode` called `shader_code.get_globals_string(...)` inside the loop over uniforms, so every buffer (re)compile cost uniforms x globals work in GDScript. Profiled on a graph of two composited materials (382 nodes, 182 buffer shaders): 77 s of a 100 s headless export. Compiling the GLSL, creating pipelines and rendering together took about 4 s. Every graph edit that changes a buffer's code (a Switch or Enabled toggle, rewiring) pays this again for each affected buffer, hence minutes of freezing in the app.
- **Change:** the globals string is computed once per shader and reused. Other callers (painter) keep the old signature.
- **Checked (2026-12-10):** headless export of `Sandbox\Vine_Over_Metal_Test_01`: 100 s to 22 s; all seven output images pixel-identical to before.

### C13. Unused textures are freed in batches, not one render-thread round trip each (speed)
- **Files:** `addons/material_maker/engine/multi_renderer.gd` (new `queue_free_rid`, `flush_free_rids`, `in_thread_drain_free`; the render thread also drains the queue before every job) and `addons/material_maker/engine/pipeline/texture.gd` (`NOTIFICATION_PREDELETE` queues the RID).
- **Problem:** every `MMTexture` that was dropped called `thread_run` to free its RID. Each call is serialised with renders and waits at least one frame. A load of two composited materials made 1134 render-thread calls, of which only 95 were renders; the render phase ran at about 100 frames a second, so it took about 11 s, almost all of it waiting for frames.
- **Change:** the RID goes onto a mutex-protected list; one deferred flush (or the next render job) frees the whole list on the render thread.
- **Checked (2026-12-10):** headless export of `Sandbox\Vine_Over_Metal_Test_01`: 21.9 s to 15.7 s (100 s before C12); all seven images pixel-identical.

### C14. A buffer skips recompiling a shader that did not change (speed)
- **File:** `addons/material_maker/engine/nodes/gen_buffer.gd` (`do_update_shader`, new `get_shader_signature`, `last_shader_signature`).
- **Problem:** every buffer generated and compiled its shader twice on load (once from `_ready`, once from the deferred update after the sources are connected), the second time with identical code (82 buffers, 169 generations).
- **Change:** a SHA-1 of the generated code (defs, code, outputs, globals, uniforms with values, 32-bit flag) is kept after each successful compile; if the next generation has the same signature, nothing is recompiled and the buffer is not invalidated. Any real change (different code, uniform name or value) compiles as before.
- **Checked (2026-12-10):** headless export of `Sandbox\Vine_Over_Metal_Test_01`: 16.0 s to 15.0 s, all seven images pixel-identical. Not yet tried in the app.

## Running
- **App (GUI):** `Godot_v4.7.2-stable_win64.exe --path <this folder>`.
- **Headless export:** run the console build of Godot with this folder as the working directory: `Godot_v4.7.2-stable_win64_console.exe --export-material --target <Unity|Godot|Blender> -o <output dir> <file.ptex>`. Files written by Export nodes are named by their Filename field.
- The first run imports assets into `.godot/` (a few minutes, git-ignored). Godot rewrites some `.import` files with different line endings; restore them with `git checkout -- '*.import'` before merging.

## Updating from upstream
1. `git fetch upstream --tags`
2. Check whether upstream changed our files: `git diff <old tag> <new tag> -- parse_args.gd addons/material_maker/engine/nodes/gen_export.gd`. If upstream fixed C1/C2/C3 itself, drop our version of that change.
3. Check the new release's Godot version in `project.godot` (`config/features`) and use a matching editor.
4. On a scratch branch: `git merge <new tag>` (or rebase `dragon-custom` onto it), resolve conflicts using the entries above.
5. Re-run the checks: a headless export must exit 0 with no script error, and an Export node with Width and Height must write that exact size.
6. Update this file (base tag, any change that moved or was dropped).
