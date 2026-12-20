# godot_mcp_server

Third-party plugin. The editor side of an [MCP](https://modelcontextprotocol.io) bridge: it lets an
AI client read and change the open project (scenes, nodes, properties, scripts, project
settings, running scenes) through a local WebSocket.

- Plugin name: *MCP Server*, version 0.13.0, author field `godot-mcp-enhanced`.
- No licence file and no upstream address came with it. Check the origin before you redistribute it.

## What this folder is, and is not

It is the part that runs **inside the Godot editor**: a WebSocket server plus the commands
it executes. The process that speaks MCP to your AI client and connects to this socket is
not in this folder, so the plugin alone does nothing until such a client connects.

## Use

1. Enable **toolbox** and switch on `community/editor/godot_mcp_server` in the Toolbox dock.
2. The server listens on `127.0.0.1`, on the first free port from **9090 to 9094**. The editor
   output prints `[MCP] Listening on port N`, and a small status panel (`ui/status_panel`) shows it too.
3. Connect your MCP client's Godot bridge to that port.

Switch the tool off in the Toolbox dock when you are not using an AI client.

## Security

- It only listens on localhost.
- On start it writes a random secret (at least 32 characters) to `<project>/.godot/mcp_editor.key`.
  A client must present it. Repeated wrong secrets lock the client out for a while.
- If no secret can be written, editor authentication is switched off and a warning is printed.
  Do not use it on a machine other people can log in to without reading `websocket_server.gd` first.
- A connected client can edit files in your project. Keep the project in git.

## What it can do

The commands are in `tools/` (scene, project, script, file, asset, visualizer) and `commands/`
(animation, animation trees, export, navigation, nodes, particles, recording, scenes, sync, tests,
UI). `editor_guards.gd` is a file-conflict guard: it stops a command from silently overwriting a
file that is open in the editor. `undo_manager.gd` records the changes as editor undo actions.

## Files

`plugin.gd` starts it. `websocket_server.gd` is the server and authentication,
`command_handler.gd` and `tool_executor.gd` run the commands, `heartbeat.gd` pings clients
every 10 s and drops one that is silent for 120 s, `utils/` has the value encoding.
