# Reuse and credit

## FaithfulTrader (Shahzeb's earlier work), 2026-12-01
FaithfulTrader is Shahzeb's earlier stand-alone app: bull / bear / judge debates on PSX stocks with a faithfulness
layer (grounding, flip, cross-agent alignment, decision consistency; levels L0 to L2), a portfolio builder, paper trading
and a Next.js UI. It was pushed to `github.com/shahzeb4444/faithful-trader` and brought into the backend repo under
`trader/` with its history (backend decision D19). Its own `docs/reuse.md` lists what it copied from the backend repo.

What this app takes from it (decision D14):
- **The contract, not the code.** `lib/models/debate.dart` mirrors FaithfulTrader's Pydantic models (`DebateRun`,
  `AgentArgument`, `Claim`, `ClaimVerdict`, `JudgeDecision`, `Prediction`, `FaithfulnessReport`, `CheckResult`, `Issue`;
  `backend/app/agents/schemas.py` and `backend/app/faithfulness/report.py` there) and its API (`POST /debate`,
  `GET /debate/{id}/faithfulness`, `backend/app/api/debate.py`). The Dart code was written new for this app; no Python
  or TypeScript was copied, and FaithfulTrader's Next.js UI was not ported.
- **The check names and order** (`grounding`, `flip`, `alignment`, `decision`) and the rule that the composite is the
  weakest available score are FaithfulTrader's (its D36); the view shows them as the backend sends them.
- **Recorded replies.** `test/fixtures/debate/*.json` are real replies of the FaithfulTrader API, made with its scripted
  fake model (its test helpers `bull_arg`, `bear_arg`, `judge_dec`) on a synthetic Mizan snapshot, by
  `trader/backend/tests/record_flutter_samples.py` in the backend repo. The prompt texts and raw model outputs were
  emptied to keep the files small; every other field is as the API sent it. Re-record with
  `cd trader/backend; python -m tests.record_flutter_samples <folder>` and copy the files here.
