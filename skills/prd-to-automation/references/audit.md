# audit mode: governance drift, script drift, validation

This mode is **read-only**. It writes nothing: no governance file, no script, no `MEMORY.md` line. It combines the audit half of `prd-to-governance` 1.2.0 (governance drift), the Audit/Sync report and Validate mode of `governance-to-automation` 1.2.2 (script drift, validation), and presents them as **one report**. Changes happen only after switching to the govern or automate mode and after the user's approval.

Shared vocabulary and the automation-contract fields: see `references/contract.md`.

For this mode, one project equals one folder. The project root is the folder that contains the governance files; confirm it if ambiguous. Read only inside it.

## Inputs

1. The four governance files `SOUL.md`, `AGENTS.md`, `CLAUDE.md`, `MEMORY.md` (plus `memory/completed-phases.md` if present)
2. The PRD, if present
3. The actual repository structure and config (build files, lockfiles, CI, app and test directories)
4. `auto-develop.sh` and its task source, if present

Missing inputs are findings, not errors: no PRD means Part A compares governance to the repository only; no `auto-develop.sh` means Part B and Part C are skipped and reported as "no automation present". Governance that is entirely missing is `[NEEDS GOVERNANCE]` with a recommendation to switch to govern.

A project whose governance came from `prd-to-governance` 1.2.0 and whose script came from `governance-to-automation` 1.2.2 shows no drift merely because the skill changed; only real mismatches are reported. A script whose header names no skill and contract version predates 1.1.0; judge it against the rules, not against the newer template text.

## Part A: Governance drift

Identify mismatches in four categories:

- **Missing** - governance says something should exist, but it does not
- **Outdated** - governance reflects a past state that is no longer true
- **Contradicted by codebase** - the repo clearly does something different
- **Needs user decision** - the mismatch is strategic, not safely inferable

Tag significant conflicts with `[GOVERNANCE DRIFT]`. Report each finding in one of three forms: "PRD says X, governance says Y", "governance says X, repository does Y", or "governance is silent on X".

Report a root cause once. When several findings follow from one open user decision (typically the task source: `label:` matchers, PR workflow, and eligibility label all depend on it), report the decision as `[USER DECISION REQUIRED]` and list the dependent findings under it instead of routing each one to govern as separate drift.

Good audit targets include:

- role mismatches between `AGENTS.md` and `CLAUDE.md`
- AGENTS.md without a *Conflict Resolution* order (Advisory: govern then uses its default order; governance from before 1.2.0 has none)
- commands in `CLAUDE.md` that the project's build files or toolchain do not provide, excluding commands marked `# planned` (`references/contract.md` section 6)
- `# planned` markers that are stale because the tool now exists (the pipeline still skips those commands)
- a `TARGETED_TEST_CMD` whose tool is not installed and that is not marked `# planned` (`references/contract.md` section 6)
- uncertainty markers left inside binding rules (for example an *Auto-Develop Policy* line whose eligibility label is `[USER DECISION REQUIRED]`)
- `MEMORY.md` contradicting itself (for example *Current State* naming open drift while *Governance Drift* says none, or open drift recorded only in the archive)
- phase plans that no longer reflect repository reality
- stack declarations in `SOUL.md` that the repo contradicts
- `MEMORY.md` current state or next steps that are stale
- MEMORY.md exceeding ~15,000 characters, the skill's own budget (`references/contract.md` section 3; suggest archive split)
- MEMORY.md containing inline completed issue entries instead of only the archive reference
- `memory/completed-phases.md` missing despite a MEMORY.md archive reference
- For projects wired to the automate mode, governance-side coherence of the automation contracts (`references/contract.md` sections 4 to 6):
  - AGENTS.md *Skill Policy* matchers that are malformed (not `<type>:<pattern>=<skill>`, or a `=` inside the pattern), use an unknown type, or overlap so two matchers resolve to different skills for one task (the pipeline would log `(ambiguous)` and inject nothing)
  - AGENTS.md `TEST_POLICY=required` with no `TARGETED_TEST_CMD` in CLAUDE.md -> `[GOVERNANCE DRIFT]` (the pipeline silently degrades to `preferred`)
  - A non-`off` `TEST_POLICY` with empty or inert `TEST_ELIGIBILITY`, or a `TARGETED_TEST_CMD` present while `TEST_POLICY` is `off`/absent -> `[NEEDS GOVERNANCE]` (partial/contradictory test contract)
  - `TARGETED_TEST_CMD` missing its literal `{TARGET}` token
  - `label:` eligibility/skill matchers on a label-less task source (local task-list / MEMORY.md "Next Up"), where only `title:` matchers can ever match
- AGENTS.md *Prohibited Actions* forbidding `git reset --hard` / `git clean` while the generated script discards its own uncommitted task work on failure paths, with no rollback exception declared in *Auto-Develop Policy* -> `[GOVERNANCE DRIFT]` (`references/contract.md` section 6)
- AGENTS.md *Current Reality* or CLAUDE.md *Current Project State* asserting that automation, the task source, or a phase does not exist while it does -> Outdated, `[GOVERNANCE DRIFT]`; volatile facts belong in MEMORY.md *Current State* (`references/contract.md` section 3)

## Part B: Script drift

Read the existing script, re-extract the parameters from the current governance with the mapping in `references/extraction-checklist.md` (the one automate Step 1 uses), and report mismatches in six classes, tagging significant ones `[GOVERNANCE DRIFT]`. Where the checklist says to ask the user, report the open question instead. User choices made in automate (models, task source, merge policy) are recorded in the script and the archive entry; a difference to governance that the archive names as the user's choice is user-choice drift, not a script defect:

- **Stale checks** - script runs commands that no longer exist in CLAUDE.md (or misses new ones)
- **Role/model drift** - script roles, runners, or model selections differ from AGENTS.md/CLAUDE.md expectations
- **Memory-rule drift** - script no longer matches MEMORY.md update rules (diff exclusion, status-line, archive ownership, no-op detection; `references/contract.md` section 3)
- **Convention drift** - base branch, label, commit format, or dependency handling diverged
- **Skill-policy drift** - `SKILL_MAP` no longer matches the AGENTS.md *Skill Policy* plus explicitly user-approved local entries (stale/missing matchers, entries with neither a policy nor a user-approval source, or overlapping rules that now resolve to `(ambiguous)`)
- **Test-policy drift** - the script's `TEST_POLICY`, `TEST_ELIGIBILITY`, or targeted-test gate no longer matches AGENTS.md *Auto-Develop Policy* / CLAUDE.md `TARGETED_TEST_CMD`

Also report these governance contract gaps explicitly:

- `[GOVERNANCE DRIFT]` when AGENTS.md sets `TEST_POLICY=required` but CLAUDE.md declares no `TARGETED_TEST_CMD` (deterministic gate unavailable → degrade to `preferred`)
- `[NEEDS GOVERNANCE]` when test fields are partial or contradictory: `TARGETED_TEST_CMD` exists while `TEST_POLICY` is off/absent, or `TEST_POLICY` is set but `TEST_ELIGIBILITY` is empty/inert. Test fields entirely absent are the valid default (`off`), not drift.

Check the script's safety and invariants as well, and report deviations as **Critical** findings:

- privileged values (`bypassPermissions`, `danger-full-access`, an unconditional merge) appear as defaults instead of behind `--unattended` / `--auto-merge` and `confirm_privileged_mode`
- `eval` is used on project commands or on the `{TARGET}` value, or the `{TARGET}` allowlist sanitisation is missing
- the checkpoint commit is not gated on a non-empty code diff; failure paths use a bare `git checkout` instead of discarding work and returning to the base branch
- critical steps (issue or task reads, checkout, checkpoint, amend, push and PR where the variant has them, reviewer/fixer/refactor/check-fix/memory runners) rely on `set -e` inside `process_issue` (the task-list variant keeps that name) instead of explicit guards
- reviewers can change the working tree unnoticed (the before/after comparison must include `MEMORY.md`), a reviewer runner inherits `--unattended` or has edit or shell tools, or the pipeline commits without verifying that `SOUL.md`, `AGENTS.md`, `CLAUDE.md` are unchanged (`references/contract.md` M7), or (header contract 1.3.0 or later) that check ignores the in-repository files a symlinked governance file points to, or a governance file not tracked on the base (no startup hash)
- `{TARGET}` is substituted unquoted, a target starting with `-` or `#` is accepted, or exit status 126/127 counts as RED (`references/contract.md` section 5)
- `FROZEN_TARGETED_TEST_TARGET`, `TARGETED_TEST_FILE`, `TEST_GATE_ACTIVE` are not reset per task
- the refactor pass runs before the correctness checkpoint, or keeps a round whose re-review was not clean
- (header contract 1.3.0 or later) the review pass rule accepts text after `LGTM` on its line, or a later line that is neither `ADVISORY:` nor `FINDINGS: 0`, or evaluates the verdict through a negated pipeline (SIGPIPE under `pipefail` reads as a pass), so a finding can hide behind the `LGTM`
- (header contract 1.4.0 or later) a task title or body reaches a prompt outside the `<issue>` block, or `--unattended` gives no warning about untrusted task text (`references/contract.md` S1)
- (header contract 1.4.0 or later) a model runner is called without `model_call`, a budget flag is missing in `build_reexec_args`, or unknown token usage is counted as 0 or does not stop the run; unknown includes a model entry without counts and a cut-off event stream, and the count of an earlier call must not be readable when a call reports none (`references/contract.md` S2)
- (header contract 1.4.0 or later) the time limit per model call is not enforced (`references/contract.md` S3). Passing `--call-timeout` on is not enough; check in the code that (a) the default is 120 minutes, (b) only `0` turns the limit off, (c) `model_call` starts the runner through the limiting function (`run_limited`), which compares the elapsed time while the call runs, (d) on expiry it kills the call's whole process group (`set -m`, `kill -- "-$pid"`, TERM then KILL), not only the direct child, and (e) it returns a failure status, never 0

A rule marked *header contract X or later* does not apply to a script with an older header: report those rules once, together, as an **Advisory** "contract X adds checks; regenerate via automate Sync", never as Critical drift.

Report as **Advisory**: (header contract 1.3.0 or later) `--issue` on a blocked or failed task exits 0, so a caller cannot tell it was not done. Also Advisory: the implementer runs under `--permission-mode default` while the project has no tool allowlist (`.claude/settings.json` `permissions.allow` or `--allowedTools`); headless runs then change nothing. Also Advisory: a reviewer uses the same model as the implementer, or all configured models come from one vendor. Judge by the model, not by the CLI or access path; a model whose vendor is unknown is no evidence of diversity. A single-model setup stays valid.

## Part C: Validation

Validate the script without running the real loop:

1. `bash -n auto-develop.sh` (syntax)
2. `shellcheck auto-develop.sh`, if available; report findings honestly, including "shellcheck not installed"
3. `./auto-develop.sh --dry-run`, if the environment allows, to confirm candidate selection works without executing models; add `--max-issues N` with N above the number of open tasks so dependency blocking is exercised. `--dry-run` must be side-effect-free; if it creates, changes, or deletes any file in the working tree (tracked or untracked, outside the ignored log directory), that is a **Critical** finding

Never execute the real pipeline loop as part of an audit.

## The report

Present one report with three parts, in this order:

1. **Governance drift** (Part A): findings by category, each with its marker and the form "X says, Y does"
2. **Script drift** (Part B): findings by drift class, then contract gaps, then safety findings; or "no automation present"
3. **Validation** (Part C): the exact commands run and their results; or "not run" with the reason

Then:

- summarize the most important mismatches and every `[NEEDS PRD CLARIFICATION]`, `[NEEDS CODEBASE DISCOVERY]`, `[USER DECISION REQUIRED]`, `[GOVERNANCE DRIFT]`, and `[NEEDS GOVERNANCE]` item
- propose the mode switch that would resolve each finding: governance-side findings go to the **govern** mode (Update/merge), script-side findings go to the **automate** mode (Sync); for user-choice drift, offer both (govern records the choice, or automate Sync reverts to the governance) and let the user pick
- ask for explicit approval before switching; the switch itself writes nothing until the target mode has presented its proposal and the user has approved it

## Quality checklist

Before presenting the report:

- [ ] Mode stated (`audit`) and no file was written
- [ ] All available governance files, the PRD, and the repository were read before any claim about commands, stack details, or phase status
- [ ] Missing inputs are reported as findings, not silently skipped
- [ ] Every governance finding is classified (Missing / Outdated / Contradicted by codebase / Needs user decision) and significant conflicts carry `[GOVERNANCE DRIFT]`
- [ ] Automation-contract coherence was checked on the governance side (matcher form, `TEST_POLICY` versus `TARGETED_TEST_CMD`, `{TARGET}` token, label-less sources)
- [ ] Script findings are sorted into the six drift classes plus contract gaps plus safety invariants
- [ ] Validation results name the exact commands and their outcome; the real loop was never run
- [ ] No drift was reported merely because the governance or script came from the origin skills
- [ ] The report ends with proposed mode switches and asks for approval instead of making changes
