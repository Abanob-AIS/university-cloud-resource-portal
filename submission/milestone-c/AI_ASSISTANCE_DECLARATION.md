# AI Assistance Declaration — CSE363 University Cloud Resource Management Portal

**Course:** CSE363 Cloud Computing · **Institution:** Alamein International University
**Team:** seven members (Milestone A proposal, 5 December 2026)
**Work period:** 1 December 2026 – 16 December 2026
**Status:** pending member signatures

## 1. Tools used

| Tool | What it was used for |
|---|---|
| **Qoder** | Start of the project. Initial Flask scaffolding, SQLAlchemy models, the PostgreSQL exclusion constraint, the first Dockerfile and Compose file, the first pytest suite, and early documentation drafts. |
| **Antigravity** | Phase 1 AWS work and Phase 2. Shell-script fixes, validation runs T1–T8 through Systems Manager, the Phase 2 student management code and Alembic revision `9c4d1e7a3b2f`, later tests, and the assembly of the final documents. |
| **Freebuff** | Final packaging on 14 December 2026. Rebuilding the Milestone B and Milestone C packages, document corrections, and the late application-code change: the future-start booking validation in `app/services/booking_service.py`, its tests and the end-to-end script update. The local suite passed 89 tests on 14 December 2026. Final documentation and redaction work on 16 December 2026. No other application code was changed. |
| **Claude** | Review and testing guidance: document review, consistency checks, and advice on test and verification steps. |

## 2. Statements

- AI tools helped write and modify application code, scripts, tests and documents. This help is stated here and is not hidden.
- Agents ran some commands with the project owner's approval. The command outputs are stored in `evidence/`; the 16 December 2026 copies are redacted, and the originals are unchanged. Agent-created test objects exist in that evidence, for example the upload key `validation/antigravity/20261207T224851Z/sample.txt` and the test bookings tagged `ANTIGRAVITY-E2E-20261207T224744Z`.
- Every test count, timing, command output and AWS response cited as file-verified comes from a real run and its stored output file. Claims without a saved file are labelled owner-reported.
- The team reviews the deliverables and is responsible for the result. The late application-code change was the future-start booking validation in `app/services/booking_service.py`; 89 tests passed on 14 December 2026 (`evidence/pytest_final_2026-12-14.txt`).
- Human control: the project owner started each AWS Learner Lab session. Snapshots, the temporary restore volume, live S3 test uploads, the bounded load test and the live Phase 2 deployment were approved before they ran.

## 3. Confirmation

Each member confirms this declaration by signature on the printed `CONTRIBUTION_LOG.md`.

| Field | Value |
|---|---|
| Declaration date | 16 December 2026 |
| Tools named above | Qoder, Antigravity, Freebuff, Claude |
| Reviewed by | **pending member signatures** — the seven members listed in `CONTRIBUTION_LOG.md` |
