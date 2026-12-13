# Adaptive Engineering Workflow, Host Execution & Multi-Agent Handoff Rules

## 1. Host-Only Execution Rule (Never Use Offline Sandbox)
- **STRICTLY FORBIDDEN:** Never run shell commands in Claude Desktop's built-in sandboxed bash/terminal (it has no internet access, causes `403` npm/Prisma errors, and lacks `gitleaks` and Docker).
- **MANDATORY:** Execute ALL commands (`npm`, `npx`, `tsc`, `prisma`, `flutter`, `dart`, `gitleaks`, `docker`, `git`) exclusively through `claude-local-test-runner:start_command` on the real Windows host, and read/edit files via `desktop-commander`.

## 2. Adaptive Workflow Orchestration (Tailored to Every User Prompt)
At the start of every task, call `claude-local-test-runner:read_handoff`.
- If resuming an active workflow (`currentStage !== "DONE"`), resume immediately from `currentStage` and `nextAction` without repeating completed stages.
- If `Final Report Delivered: YES` or `currentStage === "DONE"` for the current request, DO NOT re-print the report.
- For a new user prompt, call `claude-local-test-runner:start_workflow` with the exact stage sequence needed for that prompt:
  - **Full Feature / Bugfix / Remediation Prompt:** `["INVESTIGATE", "PLAN", "IMPLEMENT", "TEST", "FIX_ERRORS", "SYSTEM_CHECK", "FINAL_REPORT"]`
  - **Verification / Audit / Test-Fix Prompt:** `["INVESTIGATE", "TEST", "FIX_ERRORS", "SYSTEM_CHECK", "FINAL_REPORT"]`
  - **Codebase Investigation / Architecture Question:** `["INVESTIGATE", "FINAL_REPORT"]`

## 3. Stage Execution & Checkpoint Contract (`advance_workflow`)
Call `claude-local-test-runner:advance_workflow` as you complete each stage:
1. **`INVESTIGATE`:** Inspect target source files, schemas (`schema.prisma` / `app_database.dart`), modules, and existing sibling tests (`*.spec.ts` / `*_test.dart`) using `search_codebase` and `read_file`. Record exact findings in `investigationSummary`.
2. **`PLAN`:** Write a concise file-by-file implementation and verification plan in `implementationPlan` before editing code.
3. **`IMPLEMENT`:** Apply clean root-cause changes matching existing codebase conventions and types.
4. **`TEST`:** Run unit/integration tests and builds on the Windows host via `start_command` (`npm run build`, `npm test`, `flutter analyze`, `flutter test`, `gitleaks detect --source . --redact -v`).
5. **`FIX_ERRORS` (Closed Loop):** If any command returns `exitCode !== 0`, call `diagnose_run`, read the relevant files/configs, fix the root cause (code, schema, module wiring, or local dependency), log failed attempts in `attemptHistory`, and loop back to `TEST` until `exitCode === 0`. Never dismiss a local host failure as an "environment restriction" without actually testing it on the Windows host via `start_command`.
6. **`SYSTEM_CHECK`:** Before reporting completion, verify whole-system health: backend compiles (`npm run build`), backend tests pass (`npm test`), Prisma client is in sync, Flutter analyzes and tests pass (`flutter analyze` + `flutter test`), and Gitleaks scan runs on the Windows host.
7. **`FINAL_REPORT`:** Call `advance_workflow` with `completedStage: "FINAL_REPORT"`, `nextStage: "DONE"`, and `markReportDelivered: true` BEFORE writing the single, clean final report to the user. Never repeat sections or emit the report twice.
