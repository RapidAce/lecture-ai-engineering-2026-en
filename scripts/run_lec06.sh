#!/usr/bin/env bash
# Lecture 06 exercise + homework: run every step once and save all output to lectures/06/runs.txt
# Usage (from the repo root, on branch lec06):  bash scripts/run_lec06.sh
# It writes app/mcp_servers.json step by step exactly as in the exercise slides,
# then adds the server-side lines for the Basic and Implementation homework.
export PYDANTIC_AI_NO_BANNER=1
OUT=lectures/06/runs.txt
CONFIG=app/mcp_servers.json
SERVER=app/mcp_server.py
: > "$OUT"

log() { echo "$@" | tee -a "$OUT"; }

run() {  # run LABEL COMMAND...  (retries on API limits, like the Lecture 05 script)
  local label="$1"; shift
  for attempt in 1 2 3; do
    log "===== $label (attempt $attempt) ====="
    output=$("$@" 2>&1 | grep -v "UV_NATIVE_TLS")
    echo "$output" | tee -a "$OUT"
    if echo "$output" | grep -q -E "Rate limit|429|503|UNAVAILABLE|high demand|Could not connect"; then
      log "[runner] API limit or overload, waiting 60s and retrying"; sleep 60
    else
      break
    fi
  done
  log ""
  sleep 10
}

write_config() {  # write_config glossary|fetch|aws
  {
    echo '{'
    echo '  "mcpServers": {'
    echo '    "glossary": {'
    echo '      "command": "uv",'
    if [ "$1" = glossary ]; then
      echo '      "args": ["run", "python", "-m", "app.mcp_server"]'
      echo '    }'
    else
      echo '      "args": ["run", "python", "-m", "app.mcp_server"]'
      echo '    },'
      echo '    "fetch": {'
      echo '      "command": "uvx",'
      echo '      "args": ["mcp-server-fetch==2026.11.11", "--no-readability-js"]'
      if [ "$1" = fetch ]; then
        echo '    }'
      else
        echo '    },'
        echo '    "aws": {"url": "https://knowledge-mcp.global.api.aws"}'
      fi
    fi
    echo '  }'
    echo '}'
  } > "$CONFIG"
  log "[runner] $CONFIG now has: $1 step"
}

publish() {  # publish TOOL "comment": add one server.tool() line after the TODO line, once
  if grep -q "server.tool()(tools.$1)" "$SERVER"; then
    log "[runner] $1 already published in $SERVER"
  else
    python3 - "$SERVER" "$1" "$2" <<'EOF'
import sys
path, tool, comment = sys.argv[1:]
text = open(path, encoding="utf-8").read()
anchor = "# TODO(Basic homework): expose get_lecture_summary as well\n"
line = (f"{comment}\n" if comment else "") + f"server.tool()(tools.{tool})\n"
if tool == "get_lecture_summary":
    text = text.replace(anchor, anchor + line, 1)
else:
    marker = "server.tool()(tools.get_lecture_summary)\n"
    text = text.replace(marker, marker + "\n" + line, 1)
open(path, "w", encoding="utf-8").write(text)
EOF
    log "[runner] published $1 in $SERVER"
  fi
}

# ---------- Exercise ----------
write_config glossary
run "STEP 1 tools of the Lecture 05 agent" uv run python -m app.agent --list-tools
run "STEP 1 tools of the MCP agent" uv run python -m app.mcp_agent --list-tools
run "STEP 2 ask through the glossary server" uv run python -m app.mcp_agent --trace "What are the three homework levels in the AIE2026 course?"
write_config fetch
run "STEP 3 list with fetch" uv run python -m app.mcp_agent --list-tools
run "STEP 3 ask with fetch" uv run python -m app.mcp_agent --trace "Summarize the opening of https://modelcontextprotocol.io/ in three lines of English."
write_config aws
run "STEP 4 list with aws" uv run python -m app.mcp_agent --list-tools
run "STEP 4 ask with aws" uv run python -m app.mcp_agent --trace "Search the AWS documentation and explain Amazon S3 versioning in two lines."

# ---------- Homework: Basic (server side only) ----------
AGENT_BEFORE=$(sha256sum app/mcp_agent.py "$CONFIG")
publish get_lecture_summary ""
log "[runner] git status --short after the Basic edit:"
git status --short | tee -a "$OUT"
run "BASIC git diff of the server" git diff "$SERVER"
run "BASIC list (agent side unchanged)" uv run python -m app.mcp_agent --list-tools
run "BASIC ask about Lecture 2" uv run python -m app.mcp_agent --trace "What do we learn in Lecture 2?"
run "BASIC tests (course tests; my Implementation tests run later)" uv run pytest -q --ignore=tests/test_lec06_homework.py
AGENT_AFTER=$(sha256sum app/mcp_agent.py "$CONFIG")
if [ "$AGENT_BEFORE" = "$AGENT_AFTER" ]; then
  log "[runner] agent side check: app/mcp_agent.py and $CONFIG are byte-for-byte unchanged during Basic"
else
  log "[runner] agent side check: CHANGED (unexpected)"
fi
log ""

# ---------- Homework: Implementation (make_quiz with range checks) ----------
publish make_quiz "# Homework (Implementation): my own tool, make_quiz from Lecture 03, with range checks"
run "IMPL list" uv run python -m app.mcp_agent --list-tools
run "IMPL quiz in range" uv run python -m app.mcp_agent --trace "Create a 3-question quiz for Lecture 2."
run "IMPL out of range: lecture 99" uv run python -m app.mcp_agent --trace "Create a quiz for Lecture 99."
run "IMPL out of range: 20 questions" uv run python -m app.mcp_agent --trace "Create a quiz with 20 questions for Lecture 2."
run "IMPL tests (all)" uv run pytest -q

log "Done. Output saved to $OUT"
