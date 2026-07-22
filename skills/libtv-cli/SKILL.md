---
name: libtv-cli
description: Use when working with a LibTV workspace, canvas/project, node, group, model, upload, account, or asset through the official `libtv` command-line client. Use its documented CLI commands and local references instead of inventing LibTV HTTP requests or browser automation.
---

# LibTV CLI

Use the official `libtv` CLI as the authority for LibTV canvas operations. The bundled command references cover workspaces, canvases, nodes, groups, models, uploads, accounts, and common NDJSON pipelines.

## Workflow

1. Confirm that `libtv` is available with `libtv --help`. If it is missing, use the reviewed installer guidance in [scripts/install.md](scripts/install.md); on Windows, prefer a locally reviewed binary over piping a remote script.
2. Read the matching document under [commands](commands) or a concrete workflow under [examples](examples) before forming a command.
3. Use `libtv <command> --help` when the reference and installed CLI differ. The live CLI help wins; record a documentation discrepancy for later maintenance.
4. Prefer list, info, and schema commands before a mutation so the target workspace, canvas, node, or group is explicit.
5. State the command's effect and exact target before commands that create, update, upload, delete, switch a default, or log out.

## Boundaries

- Do not invent LibTV HTTP endpoints or replace the CLI with browser automation.
- Do not run `libtv login`, `logout`, uploads, or mutation commands unless the user requested that effect in the current conversation.
- Do not expose tokens, cookies, account data, or generated credentials in output.
- A canvas is a `project` in this CLI; a LibTV workspace is the container that holds canvases. See [commands/project.md](commands/project.md) and [commands/workspace.md](commands/workspace.md).
- Use project and group selection deliberately: `workspace use` sets the workspace scope, while `project use` sets a canvas scope in `.libtv/project.json`.

## Reference Map

- [commands](commands): authoritative subcommand usage.
- [examples](examples): copyable end-to-end cases and pipelines.
- [node-types](node-types): node type and field mapping.
- [model-schema](model-schema): model configuration schema.
- [scripts/install.md](scripts/install.md): reviewed installation and update notes.

## Completion

Report the executed or proposed CLI command, the resolved target scope, resulting identifiers or output, and any operation intentionally left pending for user approval.
