@AGENTS.md

## Claude Code

After Bootstrap, four long-lived Claude Code sessions run this project: the Director in its own terminal window, the other three as tabs in a second one. `.runtime/sessions.json` lists each role's session name and ID, and `docs/roles/` has each role's instructions.

- **Director:** talks to the owner.
- **Planner:** plans in plan mode at the start and for major changes.
- **Orchestrator:** runs the approved plan through Codex workers.
- **Reviewer:** reviews each completed phase.

Name every worker, subagent and extra session as [Names](docs/WORKFLOW.md#names) describes.

For every role instruction to send or reply, show the addressed handoff for the owner to relay and wait for confirmation. Use `SendMessage` directly only when the recipient has `unattendedMessaging: true` in `.runtime/sessions.json` and its live name and identity match. Fall back to relay if delivery is unavailable. The links are Director to Planner, Director to Orchestrator, Director to Reviewer, and Orchestrator to Reviewer, in both directions. Keep messages short and send the path of a file under `.runtime/` for anything longer. If you lose track of your role after a compaction, find your session name in `.runtime/sessions.json` and reread your role file.
