# plugin-sync

Runs a sync script every time the editor starts the plugin, and rescans the project when
it succeeds. It is a helper for keeping a copy of the *GDScript Linter* plugin in step with a
source project. It does nothing useful without that script.

- Plugin name: *Plugin Sync*, version 1.0.0, author field `Godot UI Automation`.
- Written for a specific project layout. No upstream address or licence file came with it, and
  its author field is not a person, so it sits in `community/` until the origin is clear.

## Use

1. Put a script in your project at `res://scripts/tools/sync-linter-plugin.sh` (Linux and
   macOS) or `res://scripts/tools/sync-linter-plugin.ps1` (Windows). What it copies is up
   to you.
2. Enable **toolbox** and switch on `community/editor/plugin-sync`.
3. When the plugin starts it runs the script (`bash`, or `powershell -ExecutionPolicy Bypass`
   on Windows), prints its output, and on exit code 0 rescans the project files. A non-zero
   exit code is printed as an error.

If the shell script is missing, it only prints a warning (`No sync script at ...`) and does
nothing. That is the normal state of a project that does not use it.

## Notes

- It **runs a script from the project, with your user's rights**, each time it starts.
  Only keep it on in projects you trust. Switch it off in the Toolbox dock otherwise.
- On Windows it does not check that the script exists before running it.

## Files

`plugin.gd` only.
