"""Lecture 06 homework tests (no LLM or API key used).

Start the real glossary server over stdio and drive it with a FunctionModel that
calls the tools with fixed arguments, so we can see exactly what comes back.
"""

import json

from pydantic_ai.messages import ModelResponse, RetryPromptPart, TextPart, ToolCallPart, ToolReturnPart
from pydantic_ai.models.function import FunctionModel
from pydantic_ai.models.test import TestModel

from app.mcp_agent import MCP_CONFIG, build_mcp_agent


def _glossary_only_config(tmp_path):
    config = json.loads(MCP_CONFIG.read_text(encoding="utf-8"))
    path = tmp_path / "mcp_servers.json"
    path.write_text(json.dumps({"mcpServers": {"glossary": config["mcpServers"]["glossary"]}}), encoding="utf-8")
    return path


def _call_once(tool_name, args):
    """A fake model: call one tool with fixed arguments, then answer with the text it got back."""

    def respond(messages, info):
        if len(messages) == 1:
            return ModelResponse(parts=[ToolCallPart(tool_name, args)])
        return ModelResponse(parts=[TextPart("done")])

    return FunctionModel(respond)


def _parts(result, kind):
    return [p for m in result.all_messages() for p in m.parts if isinstance(p, kind)]


def test_new_tools_are_published(tmp_path):
    model = TestModel(call_tools=[])
    build_mcp_agent(_glossary_only_config(tmp_path)).run_sync("Tool list", model=model)
    offered = {t.name for t in model.last_model_request_parameters.function_tools}
    assert {"glossary_get_lecture_summary", "glossary_make_quiz"} <= offered


def test_quiz_for_missing_lecture_comes_back_as_normal_message(tmp_path):
    agent = build_mcp_agent(_glossary_only_config(tmp_path))
    result = agent.run_sync("quiz", model=_call_once("glossary_make_quiz", {"lecture": 99}))
    returned = _parts(result, ToolReturnPart)
    assert returned and "No quiz for Lecture 99" in str(returned[0].content)
    assert not _parts(result, RetryPromptPart)  # not treated as an error


def test_too_many_questions_is_rejected_by_the_schema(tmp_path):
    agent = build_mcp_agent(_glossary_only_config(tmp_path))
    result = agent.run_sync("quiz", model=_call_once("glossary_make_quiz", {"lecture": 2, "num_questions": 20}))
    retries = [p for p in _parts(result, RetryPromptPart) if p.tool_name == "glossary_make_quiz"]
    assert retries  # the server refuses it before my code runs, and the model is asked to retry


def test_quiz_returns_requested_number_of_questions(tmp_path):
    agent = build_mcp_agent(_glossary_only_config(tmp_path))
    result = agent.run_sync("quiz", model=_call_once("glossary_make_quiz", {"lecture": 2, "num_questions": 3}))
    quiz = json.loads(str(_parts(result, ToolReturnPart)[0].content))
    assert len(quiz) == 3 and all(q["lecture"] == 2 for q in quiz)
