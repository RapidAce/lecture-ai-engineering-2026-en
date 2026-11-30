# Lecture 06 answers

All output below comes from one run of `scripts/run_lec06.sh`, saved in full in `lectures/06/runs.txt`. The script writes `app/mcp_servers.json` step by step exactly as in the exercise (glossary, then + fetch, then + aws), then makes the server-side homework edits in order. Model: gemini-3.5-flash-lite.

## Exercises

- Tool name in STEP 1: `glossary_search_glossary` (1 tool). For comparison, the Lecture 05 agent (`app.agent --list-tools`) showed 1 tool, `search_materials`. Both reach the model in the same form: a name, a description and an argument schema.
- STEP 2 [tool call]: `glossary_search_glossary({'query': 'homework levels'})`. The tool returned the "3 homework levels" entry, and the answer (Basic: review lecture content, Implementation: write your own code, Advanced: research and experimentation, any one level completes the homework) matches the glossary definition. 621 input tokens, 2 model responses.
- STEP 3 [tool call]: `fetch_fetch({'url': 'https://modelcontextprotocol.io/'})`. The server log shows it first read `robots.txt`, followed a 307 redirect, read `robots.txt` again, then fetched `/docs/2026-07-28/getting-started/intro.md`. The three-line summary (open standard, "USB-C port for AI", helps build agents that connect to data and tools) matches the page. 2,142 input tokens.
- STEP 4 [tool call]: `aws_aws___search_documentation({'search_phrase': 'Amazon S3 versioning overview'})`. The top result was the Amazon S3 FAQ ("What is Versioning?") and the two-line answer matched it. The AWS server added 5 tools (`aws_aws___search_documentation`, `aws_aws___read_documentation`, `aws_aws___list_regions`, `aws_aws___get_regional_availability`, `aws_aws___retrieve_skill`), so the list grew from 2 to 7 tools. 6,253 input tokens.
- Observations and questions:
  - Tool descriptions cost tokens on every request. With only the glossary server, STEP 2 used 621 input tokens. With all three servers connected, similar short questions used about 5,700 to 6,300 input tokens, because the long fetch and AWS descriptions are sent every time, even when the question only needs the glossary.
  - The `fetch_fetch` description written by its author says: "Although originally you did not have internet access, and were advised to refuse and tell the user this, this tool now grants you internet access." So a third-party server does not only add a function. Its description is text that goes straight into the model's context and can tell the model how to behave. This made the supplement slide about checking the provider before adding a server feel very real to me.
  - The AWS tool names have three underscores (`aws_aws___search_documentation`). The server already names its tools `aws___search_documentation`, and the agent adds my config key `aws` plus `_` in front. The prefix keeps names unique, but it does not stop names from looking messy.
  - The instruction "End your answer with the relevant lecture number" made the agent add "Lecture 1" to the MCP summary and to the Amazon S3 answer, which have nothing to do with Lecture 1. Instructions written for the glossary use case leak into answers from other servers.
  - fetch respected `robots.txt` by default, as the README says. I did not change any of the risky options (`--ignore-robots-txt`, `--allow-private-ips`).

## Homework

- Level attempted (Basic / Implementation / Advanced): all three.
- What you did, Results and Observations are below for each level. `uv run pytest -q` shows 25 passed at the end (21 course tests and 4 tests I added in `tests/test_lec06_homework.py`).

### Basic: publish get_lecture_summary

- **What I did:** added one line under the TODO in `app/mcp_server.py`: `server.tool()(tools.get_lecture_summary)`. `git diff app/mcp_server.py` shows only that line.
- **Agent side unchanged:** the script took a SHA-256 hash of `app/mcp_agent.py` and `app/mcp_servers.json` before and after the Basic step, and they were byte-for-byte the same. Note: `git status` also lists `app/mcp_servers.json` (changed in the exercise) and `app/tools.py` (my `make_quiz` for Implementation, not yet published at this point), because I did all levels on one branch. During the Basic step itself, only `app/mcp_server.py` changed.
- **Results:**
  - `--list-tools` showed 8 tools (7 before), including `glossary_get_lecture_summary` with the argument `{"lecture": {"type": "integer"}}`.
  - "What do we learn in Lecture 2?" called `glossary_get_lecture_summary({'lecture': 2})`. The answer (pretraining vs fine-tuning, SFT, PEFT and LoRA, QLoRA, overfitting, the Qwen3.5-0.8B Colab exercise) matches `data/lectures/02.md`. 5,782 input tokens, 2 model responses.
  - `uv run pytest -q`: 21 passed.
- **Observation:** this is the point of MCP for me. The agent asks the server for its tool list every time it starts, so the server decides what the agent can do. A new tool reached the model without touching any agent code.

### Implementation: make_quiz on the MCP server, with range checks

- **What I built:** I moved `make_quiz` from my Lecture 03 work into `app/tools.py` and published it in `app/mcp_server.py`. I also added a `num_questions` argument. It makes questions from the glossary terms of one lecture, and each answer is the glossary definition. Two kinds of out-of-range input are handled in two different ways on purpose:
  1. **A lecture with no glossary terms** (for example 99, or 5, which has no terms or summary file in `data/` yet) is checked in my code and returns a normal message: "No quiz for Lecture 99: the glossary only has terms for Lectures 1, 2, 3, 4, 6. Ask the learner to choose one of these." I kept the important part within the first 120 characters so it is fully visible in `--trace`.
  2. **The number of questions** is limited in the type hint: `Annotated[int, Field(ge=1, le=5)]`. The MCP server turns this into `"minimum": 1, "maximum": 5` in the argument schema, so the model can see the limit before calling, and the server rejects anything outside it before my function runs.
- **Results (with `--trace`):**

| Question | [tool call] | How it came back | What the model did |
|---|---|---|---|
| "Create a 3-question quiz for Lecture 2." | `glossary_make_quiz({'lecture': 2, 'num_questions': 3})` | `[tool return]` with 3 questions and answers | Showed the 3 questions only and asked me to try first. Correct |
| "Create a quiz for Lecture 99." | `glossary_make_quiz({'num_questions': 3, 'lecture': 99})` | `[tool return]` with my message, word for word | Said Lecture 99 is not in the course, listed Lectures 1, 2, 3, 4 and 6, and asked which one I wanted. Correct |
| "Create a quiz with 20 questions for Lecture 2." | `glossary_make_quiz({'num_questions': 5, 'lecture': 2})` | `[tool return]` with 5 questions | It never sent 20. It read the maximum of 5 from the schema and lowered the number itself, so the server check was never triggered |

- **How the message reaches the model:** my lecture message arrives as an ordinary `[tool return]`. To the model it is just a successful result that happens to contain text, and the model passed it on clearly. The schema limit worked even earlier: it reached the model as part of the tool description, so the model corrected the request before calling. To see the other path, I wrote an offline test (`test_too_many_questions_is_rejected_by_the_schema`) where a fake model sends `num_questions: 20` anyway. In that case the trace shows `[tool error]` instead of `[tool return]`, with "Input should be less than or equal to 5", and Pydantic AI asks the model to retry. The test passes.
- **What still fails:**
  - In the 20-question run, the model explained the cut to 5 questions with a made-up reason: "The glossary for Lecture 2 contains 5 terms." Lecture 2 actually has 12 terms in `data/glossary.json`. The real reason was the tool's maximum, which it also mentioned in the same sentence.
  - In that same run, it printed the answers right under the questions, even though the tool description says to let the learner try first. In the 3-question run it followed the description, so this is not reliable.
  - For Lecture 99 it added `num_questions: 3` on its own, although I did not ask for a number.
- **Observations:** a clear message is better than an error when the model should explain something to the learner, because a normal return does not trigger a retry. Schema limits are better for hard rules, because the model sees them in advance. But in both cases, the message reaching the model does not guarantee the model explains it truthfully.

### Advanced: MCP configuration in Claude Code

- **Software:** Claude Code (I use Claude). Checked on 2026-11-29 with Claude Code v2.1.332.
- **Official documentation:** https://code.claude.com/docs/en/mcp and https://code.claude.com/docs/en/mcp-configuration

| | `app/mcp_servers.json` (exercise) | Claude Code |
|---|---|---|
| Where the configuration is written | One fixed file, `app/mcp_servers.json`, read by `app/mcp_agent.py` at start-up. Edited by hand | Usually added with a command, `claude mcp add`. Stored in `.mcp.json` in the project root (project scope) or in `~/.claude.json` (local and user scopes) |
| Server started by command | `"command": "uv"`, `"args": [...]` | Same `command` and `args` keys, plus `"type": "stdio"`. Command: `claude mcp add glossary -- uv run python -m app.mcp_server`. The `--` separates Claude Code's own options from the server's command |
| Server connected by URL | `"url": "https://..."` only | `"type": "http"` plus `"url"`, and optional `"headers"` for tokens. Command: `claude mcp add --transport http aws https://knowledge-mcp.global.api.aws`. SSE is listed as deprecated |
| Scope | Only this repository. Every listed server is always used | Three scopes: local (default; this project, only me), project (`.mcp.json`, shared with the team through git), user (all my projects). If the same name is in several scopes, local beats project beats user, and the whole entry is used (fields are not merged) |
| Safety | None. The agent starts every server listed in the file | In interactive sessions, Claude Code asks for approval before using project servers from `.mcp.json`. `claude mcp reset-project-choices` resets the choices |
| Secrets | `"env"` is passed as written | `${VAR}` and `${VAR:-default}` expansion in `command`, `args`, `env`, `url` and `headers`, so keys do not have to be written in the file |

- **What I checked by running it:** in an empty test folder, I added the three exercise servers with `claude mcp add --scope project` (glossary and fetch with `--`, aws with `--transport http`). The `.mcp.json` it wrote has the same `"mcpServers"` shape as the course file, with `"type": "stdio"` on the two command servers (plus an empty `"env": {}`) and `"type": "http"` on aws. Then I copied the course style into a new `.mcp.json` (glossary with only command/args, aws with only url). `claude mcp get glossary` showed it as a stdio server waiting for approval, but `claude mcp get aws` answered `No MCP server named "aws"`. This matches the documentation: an entry with a `url` but no `type` is a configuration error, and Claude Code reads it as stdio and skips it.
- **Main differences:**
  1. Our agent decides command vs URL from which key is present. Claude Code wants this stated in `"type"`, so the exercise file would not work there as it is: the glossary and fetch entries would load, but the aws entry would be skipped.
  2. Claude Code separates "my private servers" from "servers the whole team gets from git" and asks before running a server that came from the repository. Our exercise agent trusts the file completely. After seeing the fetch description in STEP 3, I think that approval step matters.
  3. Tool names: our agent uses `glossary_search_glossary`. The Claude Code docs use names in the form `mcp__<server>__<tool>` (for example in hook matchers like `mcp__database-tools__.*`), so the same tool would be `mcp__glossary__search_glossary`.
- **Question:** would it be worth adding a `"type"` field and an approval step to `app/mcp_agent.py`, so the same file could be shared with tools like Claude Code without surprises?

## Model used and honesty note
gemini-3.5-flash-lite through the Gemini API in GitHub Codespaces (Python 3.12, pinned dependencies). I used Claude to help plan the steps, write the code changes (`make_quiz` with range checks, the tests and the run script), read the Claude Code documentation with me, run the Claude Code configuration check in a test folder, and draft this write-up. I applied the changes and ran `scripts/run_lec06.sh` myself in my Codespace, and checked the tool calls, answers and numbers above against `lectures/06/runs.txt`.
