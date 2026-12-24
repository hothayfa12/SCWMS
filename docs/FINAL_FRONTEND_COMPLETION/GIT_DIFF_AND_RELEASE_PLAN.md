# 08 — Git Diff Review & Final Release Plan

> **Audit Date:** `2026-12-24` | **Branch:** `feature/flutter-frontend` (`HEAD: 88c4c44`) vs `origin/main` (`989c6cb`)
> **Status:** **NO COMMIT, PUSH, OR MERGE EXECUTED** — Waiting for explicit user approval of this reviewed diff.

---

## 1. File-by-File Hygiene Classification (`git status --short`)

### A. Approved Frontend Source, Tests & Config to Stage (`61` files)
- **App & Core (`7` modified):** `frontend/lib/app/router/app_router.dart`, `app_shell.dart`, `scwms_theme.dart`, `core/auth/auth_controller.dart`, `user_profile.dart`, `core/network/dio_client.dart`, `frontend/.gitignore` (added `/coverage/`).
- **Feature Screens & Repositories (`45` modified):** All verified frontend UI repairs, Dark Mode support, by-unit Report KPIs, `S02-PO` table clipping fix (`FE-UI-01`), `S15-Dialog` Dark Mode fix (`FE-UI-02`), and **`FE-01` Purchase Order Editing** (`purchase_repository.dart`, `create_purchase_order_screen.dart`, `purchase_order_details_screen.dart`).
- **Shared Widgets (`3` modified):** `confirm_and_pagination.dart`, `kpi_card.dart`, `section_card.dart`.
- **Tests (`3` files — `1` modified + `2` new):** `frontend/test/release_audit_test.dart`, `frontend/test/purchase_order_edit_test.dart`, `frontend/test/account_and_dialogs_test.dart`.
- **Web Assets & Packages (`4` files):** `frontend/pubspec.yaml`, `frontend/pubspec.lock`, `frontend/web/index.html`, `frontend/web/favicon.ico`.

### B. Approved Project & Frontend Documentation to Stage
- **Root Docs (`3` files):** `PROGRESS.md`, `README.md`, `DECISIONS_AND_TESTS.md`.
- **Docs Folder:** `docs/DEMO_WORKFLOW.md`, `docs/REQUIREMENTS_COVERAGE_MATRIX.md`, `docs/TEAM_INTEGRATION_GAPS.md`, `docs/FINAL_SCOPE_AUDIT/`, `docs/FINAL_FRONTEND_COMPLETION/` (and audit reference reports under `docs/`).

### C. Files Strictly EXCLUDED from Git Staging
- **`backend/`**: **`0` modified files** (`git status --short -- backend` is empty).
- **`database/`**: **`0` modified files** (`git status --short -- database` is empty).
- **`frontend/.metadata`**: Untracked Flutter tool metadata — **exclude** (do not stage).
- **Automatically Gitignored:** `.env`, `frontend/build/`, `frontend/.dart_tool/`, `frontend/coverage/`, `*.log`, `*.key`, `*.p12`, `*.pfx`, `*.jks`.
- **Secrets Scan Verdict:** Automated scan of all staged candidates returned **`0` secrets, `0` passwords, `0` OAuth tokens, `0` session cookies**.

---

## 2. Exact Commands to Execute Upon User Approval (Do NOT Run Before Approval)

```powershell
cd "<SCWMS_ROOT>"

# 1. Stage ONLY approved frontend source, tests, web assets, and docs (explicit paths — never `git add .`)
git add frontend/lib frontend/test frontend/web frontend/pubspec.yaml frontend/pubspec.lock frontend/.gitignore
git add PROGRESS.md README.md DECISIONS_AND_TESTS.md docs/DEMO_WORKFLOW.md docs/REQUIREMENTS_COVERAGE_MATRIX.md docs/TEAM_INTEGRATION_GAPS.md docs/FINAL_SCOPE_AUDIT docs/FINAL_FRONTEND_COMPLETION

# 2. Final pre-commit verification
git status --short
git diff --cached --stat
git diff --cached -- backend database   # Must be empty

# 3. Commit & Push to feature/flutter-frontend (NO force push, NO merge)
git commit -m "feat(frontend): complete FE-01 PO editing, live browser QA, coverage and release docs"
git push origin feature/flutter-frontend
```

After pushing, update the Pull Request targeting `main` (`feature/flutter-frontend -> main`) with the final test metrics, `61.69%` measured LCOV coverage, 20 Chrome screenshots summary, and external deployment blockers — without merging until team review completes.
