---
name: codesys-axiscontrol
description: Add this repository's editable AxisControl SoftMotion data types, function block, and methods to an open CODESYS application using the CODESYS Development System MCP Server. Use when asked to add or integrate AxisControl in a PLC project.
---

# Add AxisControl with CODESYS MCP

Use [`AxisControl.fbslib`](../../AxisControl.fbslib) in the repository as the source. Find that repository from the user's workspace or supplied path if this skill was installed elsewhere. Read the usage contract in the [README](../../README.md) before wiring an instance to a task. The deliverable is editable project objects owned by the application.

## Identify the target

- Use `get_project_status` to verify the open project. Use `get_active_app_as_path` and `browse_project_tree` to identify the application and copy its exact dotted path. If multiple applications fit the request or a different project is open, resolve the target before writing. Use `get_application_state` to check the target's state and work with the application in offline mode.
- Inspect the application and its existing POUs for names that match the source types or `AxisCtrl`, including objects outside the intended folder. Use `search_path_by_glob` or `browse_project_tree`, then `get_structured_text_content` when a name exists. Reuse matching objects in the intended location and add missing ones. If existing objects differ or live elsewhere, surface the conflict before creating duplicates or overwriting local customizations.
- Check `SM3_Basic` with `get_libraries_referenced_in_application`. The source was checked with SoftMotion `SM3_Basic` 4.20.0.0 and uses its identifiers with unqualified access. Reuse the application's existing SoftMotion reference. If it is missing and the installed library is available, use `add_or_remove_library` on the application's actual Library Manager path. Verify the result. If the server cannot set unqualified access and precompile cannot resolve the motion symbols, report the Library Manager change described in the README. If SoftMotion itself is missing, report it as a prerequisite.

## Add the editable objects

Let `<application>` stand for the dotted path returned by CODESYS.

1. Use `create_folder` to create `AxisControl` under `<application>`, then `Types` under `<application>.AxisControl`. Reuse existing folders of those names.
2. For every `.enum` and `.struct` file under `AxisControl.fbslib/Types/`, use `create_or_replace_structured_text_object`. Set `path` to `<application>.AxisControl.Types.<filename stem>` and `source_code` to the entire file. Create the enums first, then `AxisActual`, `AxisDemand`, and `AxisDynamics`, then `AxisData`.
3. Send `AxisControl.fbslib/AxisCtrl.fb.st` to the same tool at `<application>.AxisControl.AxisCtrl`. For each `.meth.st` file in `AxisControl.fbslib/AxisCtrl.fb.st^/`, send its entire text to `<application>.AxisControl.AxisCtrl.<method name>`, stripping `.meth.st` from the filename. Keep the declaration attributes, method access modifiers, and all `END_TYPE`, `END_FUNCTION_BLOCK`, and `END_METHOD` lines. The caret folder in the source maps to child methods of the function block in CODESYS.
4. Browse `<application>.AxisControl` with `list_sub_signatures: true` and confirm all nine DUTs, `AxisCtrl`, and every method in the source folder. If a tool call fails or returns an uncertain result, inspect the project tree before retrying so a partial install can be resumed.

Use the Structured Text tools for this workflow. If the client lacks the required write tools, report which are missing and point to the [CODESYS 3.5 XML import or CODESYS 4 file-copy instructions](../../README.md#usage).

## Wire an axis only when requested

Adding the controller objects is sufficient when the user asks to add the source. For a request to wire it in, identify the existing configured `AXIS_REF_SM3` axis, its motion task, and the program that owns its commands. Use one non-retained `AxisData` and `AxisCtrl` pair per axis. Bind the pair before issuing commands and call the block once per scan in the motion task, including while stopped or faulted. Read the existing ST before editing and preserve the application's command priorities and interlocks. Use `replace_text_in_structured_text` for targeted edits. Use `add_or_remove_program_call_in_task` only if a new program actually needs a call in the confirmed task.

Use the application's supplied or existing motion limits and command inputs. Treat the README's example values as illustrations. If the axis, task, or required inputs are ambiguous, complete the source installation and ask for the missing integration detail. Keep this workflow to offline project edits and checks. Leave hardware configuration, deployment, and machine operation outside the task.

## Verify and report

Run `check_for_errors` on the application before requesting a full compile. If precompile passes, run it again with `compile: true` and inspect fresh diagnostics. Use `save_project` if the user requested a save, the tool is available, and the save covers the requested edits. Otherwise leave the project open for review. Report the application path, which objects were added or reused, whether an axis was wired in, the verification result, and whether the edits are saved.
