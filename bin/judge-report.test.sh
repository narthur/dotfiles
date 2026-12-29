#!/bin/bash
# Self-check for judge-report: pairing tool_use with tool_result, dedupe across
# subagent copies, what counts as a rejection, and --since/--until filtering.
set -uo pipefail
jr="$(cd "$(dirname "$0")" && pwd)/judge-report"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/judge-report-test.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/-proj/sess1/subagents"
fail=0
check() { # check <description> <pattern> <file>
  if grep -qE -- "$2" "$3"; then echo "ok   $1"; else echo "FAIL $1 (no match for: $2)"; fail=1; fi
}
refute() {
  if grep -qE -- "$2" "$3"; then echo "FAIL $1 (unexpected: $2)"; fail=1; else echo "ok   $1"; fi
}

use() { # use <id> <subagent_type> <description> <ts>
  printf '{"type":"assistant","timestamp":"%s","message":{"content":[{"type":"tool_use","id":"%s","name":"Agent","input":{"subagent_type":"%s","description":"%s","prompt":"p"}}]}}\n' "$4" "$1" "$2" "$3"
}
res() { # res <id> <is_error> <text> <ts>
  printf '{"type":"user","timestamp":"%s","message":{"content":[{"type":"tool_result","tool_use_id":"%s","is_error":%s,"content":"%s"}]}}\n' "$4" "$1" "$2" "$3"
}
REJ='PreToolUse:Agent hook error: Agent hook condition was not met: Nathan never agreed to the scope.'
main="$tmp/-proj/sess1.jsonl"
{
  use t1 builder "Pass one" 2026-12-07T10:00:00Z;  res t1 false "Builder done" 2026-12-07T10:05:00Z
  use t2 builder "Rejected brief" 2026-12-08T10:00:00Z; res t2 true "$REJ" 2026-12-08T10:00:30Z
  use t3 general-purpose "GP spawn" 2026-12-08T11:00:00Z
  res t3 true 'PreToolUse:Agent hook error: Agent hook condition was not met: Only builder subagents may change code.' 2026-12-08T11:00:10Z
  use t4 builder "Interrupted" 2026-12-09T10:00:00Z; res t4 true "Request interrupted by user" 2026-12-09T10:00:05Z
  # A subagent report that quotes a rejection is a pass, not a rejection.
  use t5 builder "Report quoting" 2026-12-09T12:00:00Z
  res t5 false "Found 3 results like: PreToolUse:Agent hook error: blah" 2026-12-09T12:10:00Z
  # Content as a list of text blocks.
  use t6 builder "List content" 2026-12-14T09:00:00Z
  printf '{"type":"user","timestamp":"2026-12-14T09:00:05Z","message":{"content":[{"type":"tool_result","tool_use_id":"t6","is_error":true,"content":[{"type":"text","text":"%s"}]}]}}\n' "$REJ"
  # Stop hook text outside any tool_result: ignored.
  printf '{"type":"user","timestamp":"2026-12-14T09:30:00Z","message":{"content":"Agent hook condition was not met: Undisclosed failure"}}\n'
  # Bash result that quotes the marker mid-text: ignored. One that leads with it, with no tool_use: "unknown".
  res b1 false "grep hit: PreToolUse:Agent hook error: x" 2026-12-14T10:00:00Z
  res t9 true 'PreToolUse:Agent hook error: Agent hook condition was not met: Orphaned rejection.' 2026-12-15T10:00:00Z
  # Outside --since/--until.
  use t7 builder "Old one" 2026-11-20T10:00:00Z; res t7 false "ok" 2026-11-20T10:01:00Z
  echo 'not json at all'
} >"$main"
# Subagent copy repeating t1 and t2: must not double count, and the main file is named.
{ use t1 builder "Pass one" 2026-12-07T10:00:00Z; res t1 false "Builder done" 2026-12-07T10:05:00Z
  use t2 builder "Rejected brief" 2026-12-08T10:00:00Z; res t2 true "$REJ" 2026-12-08T10:00:30Z
} >"$tmp/-proj/sess1/subagents/agent-x.jsonl"

out="$tmp/out.txt"
"$jr" --root "$tmp" --since 2026-12-01 --until 2026-12-31 >"$out" || { echo "FAIL judge-report exited $?"; exit 1; }

check "week of 12-07: 4 builder, 2 passed, 1 rejected, 1 error, 1 other" '^2026-12-07 +4 +2 +1 +25% +1 +0 +1$' "$out"
check "week of 12-14: 1 builder rejected, 1 orphan in other"          '^2026-12-14 +1 +0 +1 +100% +0 +0 +1$' "$out"
check "totals"                                                         '^total +5 +2 +2 +40% +1 +0 +2$' "$out"
check "two builder-brief rejections"         '^Builder-brief rejections \(2\)$' "$out"
check "two other rejections"                 '^Other rejections \(2\)$' "$out"
check "rejection names main session file"    '^- 2026-12-08  -proj/sess1.jsonl  Rejected brief$' "$out"
check "reason has prefixes stripped"         '^    Nathan never agreed to the scope\.$' "$out"
check "general-purpose rejection labelled"   'GP spawn \[general-purpose\]' "$out"
check "orphan rejection listed as unknown"   '\(tool_use not found\) \[unknown\]' "$out"
refute "subagent copy not used as the file"  'subagents/agent-x' "$out"
refute "--since drops November"              'Old one|2026-11-' "$out"
refute "Stop hook text not counted"          'Undisclosed' "$out"

"$jr" --root "$tmp" --until 2026-11-30 >"$out"
check "--until keeps only November"          '^total +1 +1 +0 +0% ' "$out"

[ $fail = 0 ] && echo "all ok"
exit $fail
