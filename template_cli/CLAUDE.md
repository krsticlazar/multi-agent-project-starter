@AGENTS.md

## Claude Code

After Bootstrap, four long-lived Claude Code sessions run this project, as tabs in one terminal window. `.runtime/sessions.json` lists each role's session name and ID, and `docs/roles/` has each role's instructions.

- **Director:** talks to the owner.
- **Planner:** plans in plan mode at the start and for major changes.
- **Orchestrator:** runs the approved plan through Codex workers.
- **Reviewer:** reviews each completed phase.

Name every worker, subagent and extra session as [Names](docs/WORKFLOW.md#names) describes.

**The owner talks only to the Director** and opens the other sessions just to monitor them. The Planner, Orchestrator and Reviewer send every question, doubt, report and reply to the Director, or to each other along the links below. They never ask the owner in their own chat and never wait on an interactive prompt (`AskUserQuestion`, plan approval). Only the Director asks the owner.

Use `SendMessage` when the recipient has `unattendedMessaging: true` in `.runtime/sessions.json` and its live name and identity match. If delivery fails, check `ListAgents`, retry once and continue unblocked work. Only if the recipient did not opt in or stays unreachable, show the addressed handoff for the owner to relay. The links are Director to Planner, Director to Orchestrator, Director to Reviewer, and Orchestrator to Reviewer, in both directions. Keep messages short and send the path of a file under `.runtime/` for anything longer. If you lose track of your role after a compaction, find your session name in `.runtime/sessions.json` and reread your role file.
