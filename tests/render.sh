#!/usr/bin/env bash
# Render auto-develop-template.md + prompt-builders.md into a runnable GitHub-variant script
# (dual review: claude implementer, claude Reviewer A, codex Reviewer B). Usage: render.sh <outfile>
set -euo pipefail
ref="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)/skills/prd-to-automation/references"

# First ```bash block after the given heading.
block() { awk -v h="$2" '$0 == h { on = 1 } on && /^```$/ && in_b { exit } in_b { print } on && /^```bash$/ { in_b = 1 }' "$1"; }

builders="$(block "$ref/prompt-builders.md" '## Bash blueprint' \
  | sed 's/{{PROJECT_NAME}}/Demo/; s/{{REFERENCE_DOCS}}//; s/{{GOVERNANCE_REVIEW_FOCUS}}/- No secrets in code/')"
export builders
# shellcheck disable=SC2016  # literal script text, expanded later by the rendered script
{
export R_IMPL='claude_exec "$1" --model "$MODEL" --permission-mode "$CLAUDE_PERMISSION_MODE"'
export R_REVA='claude_exec "$1" --model "$REVIEW_A_MODEL" --effort "$REVIEW_A_EFFORT" --permission-mode default --disallowedTools "Edit Write NotebookEdit Bash"'
export R_REVB='codex_exec "$1" -m "$REVIEW_B_MODEL" -c model_reasoning_effort="$REVIEW_B_EFFORT" --sandbox read-only'
}
block "$ref/auto-develop-template.md" '## Skeleton' | awk '
  function put(key, val,  i) {
    while ((i = index($0, "{{" key "}}")) > 0)
      $0 = substr($0, 1, i - 1) val substr($0, i + length(key) + 4) }
  /^# --- Prompt builders: insert the bash blueprint/ { skip = 1 }
  skip { if (/---$/) { skip = 0; print ENVIRON["builders"] } ; next }
  /\{\{FOR each entry in SKILL_MAP\}\}/ { next }
  /\{\{FOR each entry in TEST_ELIGIBILITY\}\}/ { print "  \"label:tested=include\""; next }
  /\{\{FOR each cmd in CHECK_CMDS\}\}/ { print "  \"bash checks.sh\""; next }
  /^ *\{\{END\}\}$/ { next }
  {
    put("IMPL_RUNNER_CALL", ENVIRON["R_IMPL"]); put("REVIEW_A_RUNNER_CALL", ENVIRON["R_REVA"])
    put("REVIEW_B_RUNNER_CALL", ENVIRON["R_REVB"])
    put("IMPL_LABEL", "Implementation"); put("IMPL_MODEL", "opus"); put("IMPL_RUNNER", "claude")
    put("REVIEW_A_LABEL", "Reviewer A"); put("REVIEW_A", "sonnet"); put("REVIEW_A_RUNNER", "claude")
    put("REVIEW_B_LABEL", "Reviewer B"); put("REVIEW_B", "gpt-test"); put("REVIEW_B_RUNNER", "codex")
    put("REVIEW_B_ENABLED", "true"); put("BASE_BRANCH", "main"); put("TASK_LABEL", "agent:auto")
    put("MEMORY_FILE", "MEMORY.md"); put("ARCHIVE_FILE", "memory/completed-phases.md")
    put("TEST_POLICY", "required"); put("TARGETED_TEST_CMD", "bash {TARGET}")
    put("TASK_SOURCE_HAS_LABELS", "true"); put("TOOLCHAIN_SETUP", "");
    print
  }' > "$1"
if grep -n '{{' "$1"; then echo "render: unfilled placeholder" >&2; exit 1; fi
