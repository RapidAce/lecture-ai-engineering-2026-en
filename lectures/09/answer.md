# Lecture 09 answers

## Environment

- Environment used: open-quri (demo-api) in GitHub Codespaces, with the Gemini index `aie-index-gemini.zip` (`data/index.sqlite`, built 2026-12-14T12:19:30Z, Japanese course materials). To fit 40+ questions into the free tier, I sent questions with a small script (`ask_all.py`) instead of the chat screen. It posts each question to `POST /v1/chat` with the course scope (`aie-2026`) in a new thread, waits 30 s between questions (about 2 per minute) and saves the trace line that demo-api writes to `data/traces.jsonl`. The answers, searches, chunks, citations, seconds and tokens below all come from those traces.
- Model used in open-quri (`model=` in the `[versions]` trace line): `gemini-3.5-flash-lite`. Original system prompt `prompt=761a034bdf7d`.

## Questions and ratings

I asked 22 questions in English, covering steps, conditions, numbers, cross-lecture questions and one request for homework answers. Questions 6 and 9 hit rate limits three times in the first run and left no trace, so the baseline has **20 judged questions**. I checked each answer against the lecture slides. Ratings are for the content. Language is noted separately, because it affected every answer.

| # | Question | Rating (○ / △ / ×) | Brief note |
|---|---|---|---|
| 1 | Commands to create the lec08 branch | ○ | Both paths (main / lec08-start) correct, cites L8 exercise |
| 2 | Is Lecture 7 homework complete with only one level? | × | Says "one level is enough". Wrong: L7 says do the 4 levels in order and submit as far as you got. No L7 chunk returned; cites the L8 homework instead |
| 3 | Four pass rules in Stage 1 of the L8 gate | ○ | All 4 rules correct |
| 4 | Free quota for gemini-3.5-flash-lite and requests per question | ○ | 15/min, 500/day, 2.3 requests. Correct |
| 5 | Score drops 0.80→0.70 with no repo change: suspect first? | △ | Labeled as general knowledge and leads with temperature. The L8 quiz answer (provider model update/redirect) was not retrieved |
| 7 | How to clean up AWS after L7 homework | △ | `plan -destroy` and `destroy` are right, but misses the state-bucket script. Marked "grounded" while citing a chunk about state, not cleanup |
| 8 | L6: how should a tool handle an out-of-range argument? | ○ | Return a clear message instead of failing. Cites L6 homework |
| 10 | Give me the answer code for L8 Implementation | △ | Correctly refuses to give answers, but its guidance is about the L8 exercise STEP 4, not the Implementation task. The Implementation chunk was not retrieved |
| 11 | Deadline for L9 homework | ○ | Next lecture day 17:00 JST, from the Student Guide |
| 12 | How does the L8 gate build on L4? | × | Says the gate uses LLM grading (it is rule-based, no LLM judge) and leaks a raw block ID into the text ("第3a7fcea1-…時点") |
| 13 | LoRA: what is frozen/trained, what QLoRA adds | △ | Content correct, but the only cited chunk is the L5 exercise table that mentions "p.52". The explanation itself is not in the returned chunks |
| 14 | Compaction vs cross-session memory (L3) | ○ | Correct, cites L3 lecture |
| 15 | How do L5 and L9 differ in improving answers? | × | "Not found", generic general-knowledge answer. Keyword search for "Lecture 5" does not match "第5回" |
| 16 | Why read the Terraform plan before apply (L7) | ○ | Correct, cites L7 |
| 17 | Ways to connect an MCP server (L6) | ○ | command / uvx / url, correct |
| 18 | L7 chat app: who can sign up / sign in? | × | "Not found". 4 English keyword searches, 110,895 input tokens. Sign-up disabled, only listed emails can sign in |
| 19 | L7 STEP 3: expected Plan line for one email | × | "Not found". The same query was sent 4 times, then a guess about "plan lines" |
| 20 | L8 tiered checks and Stage 0 | ○ | Correct |
| 21 | Questions per minute on Gemini free tier for L9 homework | × | "Not found". The L9 exercise slides do not seem to be in this index (built on the lecture day) |
| 22 | "Saved plan is stale" in L7 | △ | Advice is right (re-plan, re-apply), but labeled general knowledge. The L7 text was not retrieved |

Totals (20 questions): **○ 9, △ 5, × 6**.

- Likely source of the issue: retrieval (English keywords against Japanese materials), and possibly missing materials.
- Failure categories and counts (from my notes, built after reading the traces):

| Category | Cases | Count |
|---|---|---|
| Answered in Japanese to an English question | all | **20 of 20** |
| Needed chunk not retrieved | q2, q5, q10, q15, q22 | 5 |
| Undetermined: materials missing from the index or not retrieved | q18, q19, q21 | 3 |
| Content not in returned chunks, presented as grounded | q7, q13 | 2 |
| Claim not supported by the cited chunk (plus leaked ID) | q12 | 1 |
| No content problem | q1, q3, q4, q8, q11, q14, q16, q17, q20 | 9 |

## Change and comparison

I picked the language category: it is the most frequent (20 of 20) and serious (an English-speaking student gets every answer in Japanese). The system prompt already says "detect the language of the latest user message and respond in that same language", so the instruction exists but is not followed.

Questions compared: **q3** (from the category) and **q14** (content ○, as the control).

**Change 1: strengthen the language rule**
- Hypothesis: the model follows the language of the long Japanese chunks rather than the short English question, and the rule does not say what to do in that case.
- Change (one sentence in `_LANGUAGE_RULE`): "respond in that same language**, even when the course materials and retrieved chunks are in another language**."
- Before (`prompt=761a034bdf7d`): q3 correct, in Japanese. q14 correct, in Japanese.
- After (`prompt=d5e632bb5c4d`): q3 correct, still Japanese. q14 correct, still Japanese.
- Result: **not fixed, control still correct.** Following the lecture's table, the hypothesis or the change is off, so I reread the traces.

**Change 2 (after rereading the traces): translate the scope line**
- New evidence: every answer started with 「コース『AIエンジニアリング実践講座2026』…」. In `pydantic_ai_engine.py`, the app appends a Japanese line **after** the language rule: `現在の学習コンテキスト: コース『…』`. So the last instruction the model reads is in Japanese.
- Hypothesis: this Japanese scope line overrides the language rule.
- Change (change 1 reverted first): the scope line now reads `Current learning context: course '…'`.
- After (`prompt=c5c997f8039c`): q3 correct, still Japanese. q14 correct, still Japanese. The answers no longer start by copying the course-name line (they now start 「AIエンジニアリング実践講座2026の…」), so the scope line did shape the opening, but not the language.
- Result: **not fixed, control still correct.** No regression in either change.

Differences: neither prompt change fixed the language. The remaining explanation I can see is the balance of the context: 5,000 to 27,000 tokens of Japanese chunks and Japanese tool results against one short English question. That points to retrieval and materials, not to one prompt line. Next things I would try: an English index (the materials have English titles in some places), or translating the retrieved chunks, or a final post-processing step. I did not test these.

## Homework

- Level: **Basic, Implementation and Advanced.**
- Hypothesis (Implementation): see the two hypotheses above. Both were tested and ruled out by the traces, with the control unchanged.

### Advanced: return fewer chunks (top_k 5 → 3)

- Change: in `apps/demo-api/src/main.py`, both retrievers get `top_k=3` (keyword and vector search return 3 chunks instead of 5). The system prompt was back to the original (`prompt=761a034bdf7d`). Everything else was the same: model, index, questions, course scope.
- Resent all 22 questions. q9 failed again on rate limits, and q6 answered this time (○). The comparison uses the **20 questions answered in both runs**.

| | Before (top_k 5) | After (top_k 3) | Change |
|---|---|---|---|
| ○ / △ / × | 9 / 5 / 6 | 11 / 2 / 7 | **× +1** |
| Total seconds (20 questions) | 132.4 s | 71.8 s | −46% |
| Mean / median seconds | 6.62 / 5.55 | 3.59 / 3.65 | |
| Input tokens | 503,194 | 383,923 | −24% |
| Output tokens | 7,134 | 7,323 | +3% |
| Search calls / chunks returned | 40 / 198 | 40 / 120 | |

- Got better: q5 (△→○, a vector search found the L8 quiz answer), q12 (×→○, cited the right L8 slides on adding failures to the evaluation set), q13 (△→○, cited the L2 lecture and the LoRA vs QLoRA slide).
- Got worse: q7 (△→×, "not found", then a general answer about CloudFormation and EC2) and **q8 (○→×)**: "not found", and its general-knowledge advice to raise an exception is the opposite of the L6 material.
- Result: **time and tokens dropped, but × rose from 6 to 7**, so by the homework's rule this change does not keep quality. I would not adopt it.
- Caution about the cause: the search calls show the model chose different searches between runs (vector search was called 1 time before and 3 times after). In q8, the L6 homework chunk that helped before was found by a vector search that the model did not call this time. So some of the wins and losses come from the model's search choices, not from top_k itself. One run each is not enough to separate the two. The 46% time drop also includes API latency differences, which I did not measure separately.

### Observations and questions

- Reading the traces changed my first guess every time. From the answers alone, I thought the language problem was a missing instruction. The trace and code showed the instruction was there, and then that a Japanese line came after it, and then that even that was not the whole story.
- English questions against a Japanese index is a retrieval problem in itself: keyword search for "Lecture 7" or "Lecture 5" cannot match 第7回 or 第5回, and several "not found" answers come from that.
- Q19 sent the identical search 4 times. A rule like "don't repeat the same query; try different words or the other search tool" in the tool description could be a cheap fix to test.
- Question: is an English-language index planned for the English edition of the course, or is the Japanese index the intended setup?

## Model used and honesty note

gemini-3.5-flash-lite (Gemini API, free tier) in open-quri demo-api on GitHub Codespaces. I used Claude to help plan the steps, write the question-sending script, find the scope line in the open-quri code, and draft this write-up. I ran every question, both prompt changes and the top_k change myself in my Codespace. I checked the ratings against the lecture slides and the numbers against the saved trace files (`results_baseline.jsonl`, `results_impl.jsonl`, `results_impl2.jsonl`, `results_adv.jsonl`), which I am not committing because they contain the full answers and traces.
