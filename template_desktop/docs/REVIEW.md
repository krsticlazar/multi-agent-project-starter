# Code review

Adapted from [Google's code review guidelines](https://google.github.io/eng-practices/review/) ([CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)). Apply them within the project's own conventions. The [closure rules](WORKFLOW.md#review-and-verification) decide when reviewed work can close.

## Standard

Aim for better code, not perfect code. Approve a change that improves the overall health of the code, even with minor imperfections. Do not approve a change that knowingly makes it worse, unless the owner accepts it for an emergency and the task records the follow-up. Judge by technical evidence, the project's conventions and the [shared engineering guidelines](../AGENTS.md#karpathy-guidelines) rather than personal preference. Accept the author's choice between equally valid solutions.

## What to check

Read the actual diff and enough surrounding code to understand it. An implementation summary is not evidence. Check what applies to the change:

- Design and fit with the existing system
- Behavior, requirements and edge cases
- Unnecessary complexity, abstractions or dependencies
- Security, sensitive data and unsafe operations
- Performance and concurrency where they matter
- Tests and the strength of their assertions
- Naming, readability and comments that explain why
- Documentation that matches the actual behavior

Scale validation to the risk and complexity of the change. Stay within the assigned scope and do not ask for unrelated refactoring or cosmetic changes. When an issue needs expertise you lack, say so and recommend a specialized review.

## Finding labels

| Label | Meaning | Blocks approval |
| --- | --- | --- |
| `BLOCKER` | Critical correctness, security or architecture defect | Yes |
| `REQUIRED` | Meaningful issue that must be fixed before approval | Yes |
| `SUGGESTION` | Worthwhile optional improvement | No |
| `NIT` | Minor style or cosmetic point | No |
| `QUESTION` | Context needed to judge the change | Only while it could hide a blocking issue |

Give each finding its location, the problem, why it matters and a possible fix. Verify a finding before you report it, and separate confirmed defects from potential risks. Never invent defects or validation results.

## Report

- Verdict: `APPROVED`, or `CHANGES_REQUIRED` while a blocking finding is open
- Findings ordered by severity, with file and line references
- Validation performed and its limits
- Optional suggestions, only when they are genuinely useful

If you find no meaningful issue, approve without creating extra work. The workflow's review status records the reviewer and tier, and the verdict records the outcome.

## Follow-up and disagreement

After fixes, re-review the affected areas and the findings they address. Review the whole change again only when the fixes changed its design. The review cycle ends when no blocking finding remains.

Resolve disagreements with evidence. The Orchestrator settles them within the approved plan. Escalate consequential or unresolved disagreements through the Director, and record significant outcomes in [decisions](DECISIONS.md). Do not let minor disagreements delay the work.
