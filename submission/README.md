# CSE363 Final Submission — Milestone A, B and C

**University Cloud Resource Management Portal** · CSE363 Cloud Computing · Alamein International University

This folder holds the complete academic submission. The application source code, Docker files, scripts and project documentation stay at the repository root. The reports and evidence are copied from the final milestone packages.

## Milestone packages

| Milestone | Package | Report |
|---|---|---|
| A | [milestone-a/](milestone-a/) | [Milestone A proposal (PDF)](milestone-a/Milestone_A_Proposal_Final.pdf) |
| B | [milestone-b/](milestone-b/) | [Milestone B report (PDF)](milestone-b/MILESTONE_B_REPORT.pdf) · [Markdown](milestone-b/MILESTONE_B_REPORT.md) |
| C | [milestone-c/](milestone-c/) | [Final technical report (PDF)](milestone-c/CSE363_FINAL_TECHNICAL_REPORT.pdf) · [Markdown](milestone-c/CSE363_FINAL_TECHNICAL_REPORT.md) |

## Final report and key documents

- [Final technical report — PDF](milestone-c/CSE363_FINAL_TECHNICAL_REPORT.pdf)
- [Final technical report — Markdown](milestone-c/CSE363_FINAL_TECHNICAL_REPORT.md)
- [Contribution log](milestone-c/CONTRIBUTION_LOG.md)
- [AI-assistance declaration](milestone-c/AI_ASSISTANCE_DECLARATION.md)
- [Cost estimate](milestone-c/COST_ESTIMATE.md)
- [Manual verification guide](milestone-c/MANUAL_VERIFICATION_GUIDE.md)
- [Final checklist](milestone-c/FINAL_CHECKLIST.md)
- [Proposed least-privilege S3 policy](milestone-c/PROPOSED_LEAST_PRIVILEGE_S3_POLICY.md)
- [Milestone B package README](milestone-b/README.md) and [Milestone C package README](milestone-c/README.md)

## Architecture

- [Deployed architecture diagram — PNG](milestone-c/architecture/aws_deployed_architecture.png)
- [Deployed architecture diagram — SVG](milestone-c/architecture/aws_deployed_architecture.svg)
- [Mermaid source](milestone-c/architecture/aws_deployed_architecture.mmd)
- [Architecture overview](milestone-c/architecture/ARCHITECTURE_OVERVIEW.md)

## Evidence

- [Milestone C evidence](milestone-c/evidence/)
- [Milestone C AWS evidence](milestone-c/evidence/aws/)
- [16 December 2026 redacted verification](milestone-c/evidence/final_2026-12-16/)
- [Milestone B evidence](milestone-b/evidence/)
- [Milestone B AWS evidence](milestone-b/evidence/aws/)

## How to verify

1. Read [docs/TESTING.md](../docs/TESTING.md) for the test commands, coverage and T1–T8 summary.
2. Start the local stack from the repository root with `docker compose up -d --build` and follow the setup steps in `docs/TESTING.md`.
3. Run the automated tests with a disposable `_test` database by using the `pytest` command in `docs/TESTING.md` (expected: 89 passed).
4. Check `http://127.0.0.1/healthz` and the workflow commands in `docs/TESTING.md` and `scripts/e2e_check.sh`.
5. Use [MANUAL_VERIFICATION_GUIDE.md](milestone-c/MANUAL_VERIFICATION_GUIDE.md) for read-only AWS checks and historical evidence checks.
