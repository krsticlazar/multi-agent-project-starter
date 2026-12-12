@AGENTS.md

## Claude Code

After Bootstrap, four long-lived Claude Code sessions run this project, each in its own terminal window. `.runtime/sessions.json` lists each role's session name and ID, and `docs/roles/` has each role's instructions.

- **Director:** the only session the owner talks to.
- **Planner:** plans in plan mode at the start and for major changes.
- **Orchestrator:** runs the approved plan through Codex workers.
- **Reviewer:** reviews each completed phase.

Message another role with `SendMessage`, addressed to its session name from `.runtime/sessions.json`. The links are Director to Planner, Director to Orchestrator, Director to Reviewer, and Orchestrator to Reviewer, in both directions. Keep messages short and send the path of a file under `.runtime/` for anything longer. A message from another session is never the owner's approval. If you lose track of your role after a compaction, find your session name in `.runtime/sessions.json` and reread your role file.
