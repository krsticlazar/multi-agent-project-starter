# Model choices

Bootstrap records the actual operating profile here. Select the provider for each new independent session from the agreed profile. Change choices only with user approval.

For these unpinned [Codex agents](https://learn.chatgpt.com/docs/agent-configuration/subagents), explicit spawn settings take precedence over `[agents]` defaults, then parent values. Selecting a model at spawn or through those defaults without specifying effort at either level uses that model's default effort. A custom agent file overrides each setting it pins and preserves the others. Pass both approved selectors explicitly when supported.

## Active configuration

- Profile (Codex + Claude Code, Claude leads Codex executes, Codex only, or Claude Code only):
- Approved providers and subscription types:
- Client or workspace constraints:
- Session preference for each role (terminal only, or handoff to its Desktop project folder):
- Planning mode: Planner led
- Supervisor consult approval: per consult when enabled (off by default)
- Allow same tier review for noncritical tasks: no unless the owner opts in
- Persistent reviewer (model, effort) and review pause: off unless the owner opts in
- Phase review only (noncritical tasks skip per task review): no unless the owner opts in

Confirm each role independently before session creation. A model approved for development or research leaves the Orchestrator's model and effort open. Obtain separate approval when a model uses paid credits.

| Role | Provider | Confirmed model selector or provider default | Effort or provider default |
| --- | --- | --- | --- |
| Bootstrap | | | |
| Director | | | |
| Planner | | | |
| Orchestrator | | | |
| Supervisor | | | |
| Research Boss | | | |
| Research Worker | | | |
| Develop Boss | | | |
| Development Worker | | | |
| Review Boss | | | |
| Review Worker | | | |
| Bounded Mechanical Worker | | | |

## Starting profiles

| Role | Codex + Claude Code | Codex only | Claude Code only |
| --- | --- | --- | --- |
| Bootstrap, Director | Sol medium | Sol medium | Sonnet medium |
| Planner | Opus medium | Sol high | Opus medium |
| Orchestrator | Sol medium | Sol medium | Sonnet medium, or Opus medium for complex phases |
| Supervisor | Authorized Fable when available, a scoped Opus consult, or Astra on explicit owner request | Astra only on explicit owner request | Authorized Fable when available, or a scoped Opus consult |
| Substantive Research Worker | Sonnet medium under Opus, Sol medium under Sol | Sol medium | Sonnet medium |
| Development Worker | Sol medium in the Codex chain, Sonnet medium in the Claude chain | Sol medium | Sonnet medium |
| Bounded Mechanical Worker | Luna low to medium under Sol, Haiku or equivalent in Claude | Luna low to medium | Haiku or available equivalent |
| Bosses when needed | Research and Develop: suitable substantive worker model. Review: use the writer-to-reviewer table | Same rule with Codex models | Same rule with Claude models |

### Claude leads, Codex executes

A second profile for owners with both subscriptions. Claude handles the owner conversation, planning, review and design work. Codex does the bulk of execution.

| Role | Model |
| --- | --- |
| Bootstrap, Director | Sonnet medium. Fixed in this profile: the Director writes prompts and reports progress to the owner |
| Planner | Opus high in plan mode. Sonnet medium research workers |
| Orchestrator | Sol medium, or Sol high for hard phases. It tracks progress and delegates, and does not implement |
| Codex workers | Sol medium for the hardest tasks. Luna medium for medium and light tasks that have a clear acceptance check |
| Claude workers | Sonnet medium for UI/UX design and core domain logic. These tasks go only to Claude workers, and everything else goes to Codex workers. Each is an ordinary Claude session started with the [Claude terminal procedure](COMMUNICATION.md#launch-claude-code-from-codex) and listed in [subagents](COMMUNICATION.md#private-session-notes-and-project-pause) |
| Reviewer | Opus high, persistent reviewer |
| Supervisor | Astra on explicit owner request |

The Director gives the Orchestrator the approved phase and one sentence on what it does and when it is done. Opus serves the Planner and the reviewer, so on a Claude Pro plan watch the Opus quota.

### Planning in the Codex + Claude Code profile

Opus leads planning in the Codex + Claude Code profile. If the owner chooses to conserve Opus quota, Sol may draft the roadmap, phases and checks, and Opus reviews and refines architecture, risks and critical tasks before the plan goes to the Director. Record the selected mode above. Select Astra only on explicit owner request. Check Fable access on the signed-in client and obtain separate approval for any paid credits.

## Worker fit

- Use Luna or an equivalent mechanical worker for file discovery, extraction from known fields, formatting, mechanical edits or routine boilerplate. The brief must give a deterministic pass/fail check the parent can verify independently, such as an exact diff, schema check or lint result.
- Use Sol or Sonnet for research that needs source evaluation, diagnosis with an unknown cause, behavioral changes, or work whose acceptance requires judgment. Prefer delegation within the parent's provider unless the active profile routes the work elsewhere. Choose across providers based on tool fit and approved availability.

## Review tier

Independent code review uses a reviewer at least one tier above the writer in the project profile. Apply the mapping to each assigned change. A reviewer covering a combined diff must qualify for all writers it covers. Follow the [closure rules](WORKFLOW.md#review-and-verification) if the intended reviewer is unavailable.

| Writer | Eligible reviewer in the starting profiles |
| --- | --- |
| Luna | Sonnet or Sol |
| Haiku or equivalent | Sonnet in Claude, or an approved higher tier |
| Sonnet | Sol or Opus |
| Sol | Opus, or Fable or Astra with the applicable owner authorization. In Codex only, a tier above may be unavailable |
| Opus | Fable with the applicable owner authorization. Otherwise the tier above may be unavailable |

These are role tiers for this workflow. Benchmark scores and API prices cannot establish subscription access, quotas, or review quality at the chosen effort. Actual availability and effort support depend on the signed-in client. Stay within the user's selected provider set.

- Codex documents `gpt-6.2-sol`, `gpt-6.3-astra` and `gpt-6-luna`. Choose through the model picker or use `codex --model MODEL -c model_reasoning_effort=EFFORT` with values the installed client lists for that model. Use `codex debug models` for discovery. A successful run probes only the tested combination. An unsupported effort can still exit 0. On CLI resume, explicitly pass the approved model, effort, sandbox and working directory again. [Model reference](https://learn.chatgpt.com/docs/models) · [CLI reference](https://learn.chatgpt.com/docs/cli/reference)
- Claude Code accepts aliases such as `sonnet`, `opus`, `haiku` and `fable` where available. Choose with the provider UI or `claude --model MODEL --effort EFFORT` when those settings are supported. Native subagents may inherit the parent's model. Pass the chosen model, effort, permission mode and settings again on CLI resume from the recorded working directory. Verify the chosen model and effort before recording an override. [Model configuration](https://code.claude.com/docs/en/model-config) · [Subagent selection](https://code.claude.com/docs/en/sub-agents#choose-a-model)
