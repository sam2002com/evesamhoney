## Cost and Context Optimization

Always optimize for minimal token and context usage.

1. Do not read the entire repository unless explicitly required.
2. Before modifying code, identify the minimum files required for the task.
3. Prefer targeted file reads and searches over broad repository exploration.
4. Do not repeatedly reread files already understood in the current task.
5. Reuse existing services, components, utilities, and database models.
6. Do not rewrite working code unnecessarily.
7. Do not inspect unrelated modules.
8. Keep responses concise; summarize completed work instead of explaining every change.
9. Do not generate unnecessary documentation or code comments.
10. Run only tests relevant to the changes unless a full test suite is explicitly requested.
11. Fix the root cause rather than repeatedly applying speculative changes.
12. For large features, work incrementally:
    - Analyze
    - Plan
    - Implement
    - Test
    - Fix
13. Before starting a large task, provide a short implementation plan and list the files/modules expected to change.
14. Do not make architectural changes without first explaining why they are necessary.
15. Never duplicate functionality that already exists elsewhere in the codebase.
16. Use `/btw` for quick side questions when appropriate.
17. When a task is complete, give a concise summary of:
    - files changed
    - functionality implemented
    - tests run
    - remaining issues

### Context Control

For every task:

- Start with the smallest relevant context.
- Search before reading large files.
- Read only the relevant sections of large files.
- Do not load logs, generated files, build artifacts, dependencies, or unrelated documentation unless necessary.
- Prefer project documentation in `docs/` over rediscovering architecture from the entire codebase.
- If the required context is unclear, ask before exploring a large portion of the repository.

### Implementation Rule

Do not start coding immediately on complex tasks.

First:
1. Inspect the relevant existing implementation.
2. Identify reusable components/services.
3. Produce a concise plan.
4. Implement only the requested scope.
5. Test the affected functionality.

## Token Efficiency Rules

1. Do not scan the entire repository for every task.
2. Read CLAUDE.md first.
3. Identify the smallest set of files relevant to the request.
4. Search filenames/symbols before opening files.
5. Do not reread unchanged files already understood in the session.
6. Do not read vendor/, node_modules/, build/, cache/, logs/,
   generated files, or large data files unless explicitly required.
7. Inspect database/schema files only when the task requires them.
8. Make the smallest change necessary.
9. Do not refactor unrelated code.
10. Do not provide lengthy explanations after coding.
11. After completing the task, report only:
    - files changed
    - what changed
    - tests performed
    - unresolved issue, if any

---

# EHMS permanent project instructions
Read SRS.md and BUILD_INSTRUCTIONS.md first. SRS requirement IDs are the scope baseline. Existing templates determine implementation conventions; do not replace their architecture without approval. Keep a compact docs/PROJECT_MAP.md and docs/PROGRESS.md with decisions, changed files, tests, next task and requirement IDs. Read these on resume instead of rescanning the repository. Inspect targeted files with search; exclude vendor, node_modules, build, caches, binaries and secrets. Do not repeatedly read full logs or documents. Use focused diffs and concise summaries; do not claim exact token savings. Preserve existing user changes. Never expose credentials, reset databases, deploy to production or perform destructive commands without explicit permission. Use local/test environments. Implement one vertical slice at a time; run relevant tests and update progress before proceeding. Do not fabricate test results. Ask only for blocking decisions; record reversible assumptions. Backend owns authorization, lifecycle and stock integrity. Offline writes must be idempotent. Do not silently expand scope beyond SRS. Follow BUILD_INSTRUCTIONS.md for phase gates.

