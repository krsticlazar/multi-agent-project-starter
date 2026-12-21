# Project workflow

## Roles and routes

| Role | Default context beyond AGENTS.md | Reports to |
| --- | --- | --- |
| [Bootstrap](../ASK_ME.md) | Existing project settings, installed files, model and add-on choices, runtime setup | User |
| [Director](roles/director.md) | Project brief, memory, plan approval, task index, idea queue and relevant routes | User |
| [Planner](roles/planner.md) | Clarified requirements, existing plan and architecture, selected research | Director |
| [Orchestrator](roles/orchestrator.md) | Approved plan, relevant requirements, architecture and decisions, memory, task index and runtime | Director |
| [Research Boss](roles/research-boss.md) | Research brief, constraints and relevant sources | Orchestrator |
| [Develop Boss](roles/develop-boss.md) | Approved work scope, task dependencies, write limits and worktree instructions | Orchestrator |
| [Review Boss](roles/review-boss.md) | Relevant diff, acceptance criteria and verification references | Orchestrator |
| [Task workers](roles/worker.md) | Assigned task, narrowly scoped files and parent route | Assigned Boss, Planner or Orchestrator |
| [Supervisor](roles/supervisor.md) | One consultation brief and evidence needed to answer it | Assigned Director, Planner or Orchestrator |

Bootstrap prepares the environment once. The Director and Orchestrator persist as roles across session rotations. Activate the Planner for initial design and major approved revisions. Activate Bosses for work that benefits from coordination. Use the Supervisor on demand. The same role can use different physical sessions over time. An enabled Supervisor or persistent reviewer is one session per project: record its ID in `.runtime/STATE.md`, send every request to that ID, and start a new one only on [rotation](COMMUNICATION.md#rotation). A business task, native subagent, Git branch and Git worktree have their own lifecycles.

### Load context in layers

1. Read the global rules.
2. Open the project records you need.
3. Read the assigned role and relevant parts of this workflow.
4. Load the assigned task and the listed files or references.
5. Read specific runtime information when routing, checking pause or recovering a session.

Read targeted sources and diffs. Keep transcripts and wholesale repository scans out of routine handoffs. Use native permissions or a read-only sandbox when actual access needs to be restricted.

## Approval and execution

1. After [Bootstrap](../ASK_ME.md), the user brings a request to the Director. The Director clarifies outcomes and constraints and updates [PROJECT.md](../PROJECT.md).
2. For initial planning or major changes, start the Planner with a clean brief. The Planner returns the roadmap in the [plan format](../PLAN.md#phases-and-completion-checks) to the Director. Complete the [revision approval and publication rules](#plan-revisions-and-patch-integration) before step 3.
3. Confirm the Orchestrator's provider, model, effort and Desktop preference explicitly before launch. Start a fresh parent session (Orchestrator, or Astra parent when owner-approved) for each phase. Verify the created session's role, checkout, effective model and effort, requested Desktop project, and shared pause state. Supply the approved revision ID, canonical plan reference, constraints and parent route. Assign only one explicitly authorized phase or slice. Stop at its end or before any operation that needs separate approval.
4. The Director assigns a stable request ID, such as `REQ-001`, and hands the Orchestrator a request-level `TASK` before individual task IDs exist. The Orchestrator checks the approved scope. It allocates task IDs `TASK-001`, `TASK-002` and so on in the [Task Index](../tasks/INDEX.md), identifies dependencies, and assigns ownership. Use the [task template](../tasks/TEMPLATE.md) where a durable record is useful. A small subordinate action can inherit its parent's task ID when it reports within the same session.
5. The parent analyzes the work, writes a short, self-contained brief and delegates implementation and tests directly by default. Unless the owner selected a different [worker model](MODELS.md#worker-fit), use `gpt-6.2-sol` at medium effort for bounded work, including scripts and tests. Escalate the same task to high effort only after a failed review. Reserve `gpt-6.3-astra` workers for hard cross-cutting work, subject to owner-approved model choices. Add a Boss only when two or more concurrent streams need a combined result, more than one worktree patch needs coordination, or an independent review has several distinct questions. Workers can delegate independent, narrower subproblems within native limits. Start two or three independent workers at most by default. Every brief contains the goal, expected output, ownership, scope, constraints, references, relevant installed [add-ons](PLUGINS.md), dependencies, acceptance checks and parent route. When a harness cannot spawn at the required depth, run the narrower work in the existing worker or let its parent spawn the child directly.
6. A worker confirms the scope, performs and verifies the assignment, and reports to its parent. Dependents start after inputs are available. Checkpoint before handing off. The parent reads only the actual diff and test output for the delegated work, without rereading whole files. Accept it against the brief after independent review. Verify against the relevant plan and user requirements before closing a task or integrating a change.
7. The Orchestrator records the terminal status, updates memory and records one `REPORT` for the Director's next turn. Report review and verification separately. Include outstanding checks, blockers, references, available usage and a next step within scope. A failed connection or provisional result keeps its check open. After a phase, give the Planner a compact summary of capabilities, gaps, selected tools, verified results and pending decisions. Keep operational commands, transcripts and logs in execution records, with private evidence stored locally. The Director summarizes for the user.
8. If an independent idea arrives during execution, the Director records it in the [Idea Queue](../tasks/QUEUE.md) and tells the user it is queued. Honor any explicit request to steer or stop active work.

Authorize local preparation, access checks, read-only inspection and changes to external systems separately when they carry different permissions or risks.

For parallel code edits use [worktrees and patch integration](WORKTREES.md), which keeps shared records in the integration checkout. Research and read-only review can normally share an existing checkout. Pass the integration root to workers. Keep each worker's source changes in its assigned working directory and exchange small reports.

### Optional direct execution for one task

Keep Director and Orchestrator separate by default. If the owner explicitly opts in and records the choice in this document, the Director may temporarily coordinate one authorized, noncritical task in the same session. It must need no plan revision, sensitive operation or worktree, and must not overlap an active assignment. The Director applies the Orchestrator's pause, delegation and closure rules, allocates the task ID in the shared index and reports directly to the owner. Send other requests to the Orchestrator's verified session.

## Review and verification

The Planner marks critical work in the plan. The Orchestrator checks the classification again against the actual scope before dispatch. Treat security, authentication or secrets, sensitive data handling, migrations or deletions, destructive or irreversible changes, public contracts, payment or spending, and production deployment as critical. Validate acceptance criteria against observable evidence, such as test output, a build or an exact comparison. Send each change to one fresh read-only reviewer with only the actual diff, brief and test output. After fixes, rerun the checks and send the revised change to a fresh reviewer. Reviewers follow the [review guide](REVIEW.md). Record the writer model, acceptance evidence, review verdict and these statuses in the [task record](../tasks/TEMPLATE.md):

- Review: `REVIEWED` for a completed independent review at the [required tier](MODELS.md#review-tier), `REVIEWED_SAME_TIER` for an independent review by an equal tier, `REVIEW_UNAVAILABLE` with its reason, or `NOT_REQUIRED` for work with no change to review.
- Verification: `PASSED` when the required checks passed, `FAILED` when a check failed, or `NOT_RUN` with its reason when checks remain unrun. Record each check's actual result when evidence is mixed.

Close critical work only with `REVIEWED` and `PASSED`, or with `REVIEWED_SAME_TIER`, `PASSED` and an explicit owner waiver recorded in the task. If a stronger reviewer is unavailable, keep the task open and have the Director present the options: wait, authorize an available stronger reviewer, or explicitly accept a fresh same tier review. For noncritical work that needs review, the same tier is acceptable only under recorded owner approval. In either case, unresolved [blocking findings](REVIEW.md#finding-labels) or failed or unrun required checks keep the task open. A report can close the assigned execution slice while recording a blocked task. After material fixes or newly run checks, update their evidence before closure.

If the owner enabled a persistent reviewer, the Orchestrator sends it each completed phase as a whole, separately from the fresh per-change reviewers. The phase closes only when the reviewer approves it. If the reviewer reports findings that must be fixed, the Orchestrator assigns the fixes and sends the phase back to the same reviewer until it approves. The reviewer reports findings and guidance directly to the Orchestrator. The Orchestrator records each recurring mistake as a one-line lesson under Review lessons in [memory](../MEMORY.md) and puts the relevant lessons into every new brief. If the owner also chose a review pause, start no new development while a review runs.

Record observable usage and rework in the task record when useful. At a phase boundary, summarize meaningful patterns in [memory](../MEMORY.md) and model choices that result from them in [decisions](DECISIONS.md). Compare first pass acceptance, rework and observed usage across comparable tasks before proposing a profile change. Use the existing task records and parent route for continuity.

## Ownership

| Path | Primary writer |
| --- | --- |
| `ASK_ME.md` | Starter maintainers |
| `AGENTS.md`, `CLAUDE.md`, `docs/WORKFLOW.md`, `docs/REVIEW.md`, role instructions, provider configuration | Bootstrap or owner-approved revision |
| `PROJECT.md`, `tasks/QUEUE.md` | Director |
| `PLAN.md` goals, components, phases and risks, `docs/ARCHITECTURE.md` | Planner |
| `PLAN.md` revision table and execution approvals | Director |
| `PLAN.md` execution checklist | Orchestrator |
| `MEMORY.md`, `docs/DECISIONS.md`, `tasks/INDEX.md` | Orchestrator |
| `docs/MODELS.md`, `docs/PLUGINS.md` | Bootstrap or owner-approved revision. |
| `tasks/TASK-XXX.md` | Assigned worker. Orchestrator allocates the ID and assignment. |
| Private session notes | One designated writer updates `.runtime/STATE.md` in the primary checkout. The Orchestrator owns `.runtime/subagents.md`. [Communication guide](COMMUNICATION.md#private-session-notes-and-project-pause) |

Other agents propose edits to the writer. Separate the task document's lifecycle from the worker's session lifecycle. An interrupted session can be replaced while its task remains in progress or paused.

### Plan revisions and patch integration

1. The Planner prepares the proposed Planner-owned plan sections in a revision-specific draft in `.runtime/plans/`. Give each submitted draft a unique revision ID and keep its content immutable. Any change requires a new ID. Return the ID, draft path and SHA-256 hash to the Director. Hash only the Planner-owned sections in plan order, including their headings, joined by a single blank line, encoded as UTF-8 without a BOM with LF line endings and one final newline.
2. The Director presents that revision to the owner and records the ID, draft reference, hash and approval evidence in [PLAN.md](../PLAN.md#execution-approvals). Record phase or slice authorization separately for the same revision. The Planner verifies the approved draft hash, then updates only the Planner-owned sections of the canonical plan to match it. Preserve the approval records and execution checklist. The Director verifies that the published content matches the approved draft and marks the current revision in the revision table.
3. Before any execution dispatch, including direct execution or delegated work, verify the current revision ID, compare the hash of the published Planner-owned sections with the approved hash and check authorization for that revision and scope. This also works in a fresh checkout without the private draft. If the content, revision or authorization does not match, stop and ask the Director to reconcile the records. Previous approvals do not authorize changed plan content.
4. The Orchestrator is authorized to apply reviewed worker patches in the integration checkout as part of coordination. Follow the [worktree procedure](WORKTREES.md), including assigned path checks, diff review, patch applicability, conflict handling and verification of the integrated result. Keep existing owner approvals, required independent reviews and Git publishing rules in force. Delegate implementation and required tests to workers.

## Events and escalation

Use [the communication guide](COMMUNICATION.md) for routing, handoffs and session identity checks. Send a message for an assignment, meaningful blocker, terminal outcome, consultation or user decision. Use native completion events to recover failures and capture progress when available. Do not acknowledge routine reports, ping for status or retry automatically.

Escalate blockers through the immediate parent. The Planner or Orchestrator can propose a Supervisor consult. The Director can request one on the owner's behalf. Use one scoped question and one result. Record at least one trigger number in the brief:

1. A costly to reverse architecture decision, such as a persistent data model or system boundary.
2. A complex plan or decision affects multiple components, external systems or repositories and needs independent judgment about their boundaries or failure modes.
3. A decision materially affects security, privacy, sensitive data or spending.
4. Planner and Orchestrator still disagree after one exchange of written positions.
5. The owner asks for a second opinion.

Flag qualifying decisions during planning and resolve required consultations before execution authorization. Check the approved model and current access before launch. The Director asks the user for decisions that change agreed scope, technologies, risk or spending. Resolve small implementation choices within the approved plan.

## Checkpoint and rotation

Checkpoint at significant phase starts, task completion, important decisions, blockers, responsibility changes and any coordinated pause. Keep the task index and related task records current. Commit verified changes when the Git control mode permits so progress survives rotation and usage limits. Use the [checkpoint skill](../.agents/skills/project-checkpoint/SKILL.md) for the minimum content.

Keep memory aligned with the latest verified checkpoint and scope. Use the [Git publishing procedure](GIT_SETUP.md#publish-an-approved-checkpoint) for relevant changes. Continue within the approved scope when Git has nothing to commit.

Use native compaction for ordinary context pressure. Rotate at every phase boundary and when old context is interfering. Recover the durable checkpoint in the fresh parent session. Use [the communication guide](COMMUNICATION.md) to move the route and retire the old assignment together. Let only one session own active work at a time. Preserve prior history and pending results.

## Coordinated pause

A confirmed limit on any active provider pauses new development project-wide. Distinguish exhausted subscription allowance from transient throttling, authentication failures and context overflows. Record known evidence and a reset time only if the provider states one.

1. Have the designated writer record the affected session and the project pause in `.runtime/STATE.md`. Check project-wide pause before each dispatch or restart.
2. Bring workers to a safe boundary and checkpoint unfinished changes and reports. Avoid forceful interruption during operations that could damage project state. They may need a user or native session action to stop.
3. Record affected tasks as `PAUSED` in the index where appropriate. Notify the Director or save the report as a handoff. Continue tracking resumable state without starting new development.
4. Resume only after user approval. Recheck provider availability and pending work. The Director may offer a substitution, such as Opus to Sol or Fable to explicitly requested Astra. Record any approved substitution in [model choices](MODELS.md). A substitution never starts automatically or clears the pause by itself.
