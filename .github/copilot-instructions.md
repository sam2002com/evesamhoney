# Copilot Development Instructions

## Primary Goal

Work efficiently and minimize unnecessary context, model usage, and token consumption
while maintaining correctness.

## Context Optimization

- Do NOT scan the entire repository unless the task genuinely requires it.
- Start by identifying the smallest set of files/modules relevant to the task.
- Search for existing implementations before creating new ones.
- Read only the relevant portions of large files.
- Do not repeatedly read files that have already been inspected.
- Do not inspect generated files, build outputs, dependencies, caches, or logs unless required.
- Prefer existing documentation over rediscovering architecture from source code.
- Do not modify unrelated files.

## Before Coding

For complex tasks:

1. Understand the requested behavior.
2. Search for the existing implementation.
3. Identify dependencies and affected modules.
4. Make a short implementation plan.
5. Implement only the required scope.

For simple tasks, do not spend unnecessary time producing a large plan.

## Reuse

Always prefer existing:

- services
- repositories
- components
- utilities
- API clients
- database models
- validation
- authentication
- authorization
- error handling
- UI components

Do not create duplicate functionality when an existing implementation can be reused.

## Multi-Module Changes

When a change crosses multiple modules:

- Trace the existing flow first.
- Modify only the modules necessary to complete the feature.
- Preserve existing interfaces unless there is a clear reason to change them.
- Keep frontend, backend, database, and API contracts consistent.

## Coding

- Make the smallest correct change.
- Do not refactor unrelated code.
- Do not rename files/classes/functions unless necessary.
- Do not introduce new dependencies unless necessary.
- Follow existing project conventions.
- Keep comments concise and only add comments that provide meaningful information.

## Testing

After changes:

1. Run the smallest relevant test/build.
2. Fix errors caused by the implementation.
3. Do not automatically run the entire test suite unless necessary.
4. Do not repeatedly run expensive builds when a targeted test is sufficient.

## Debugging

When something fails:

1. Read the actual error.
2. Locate the root cause.
3. Inspect the relevant code.
4. Make one focused fix.
5. Re-run the relevant test.

Do not make multiple speculative changes at once.

## Communication

Keep responses concise.

At completion report:

- What changed
- Files changed
- Tests/builds run
- Any remaining issue

Do not provide long explanations unless requested.

## Architecture

Do not introduce architectural changes without first explaining why they are necessary.

Do not rewrite working systems simply because another approach is preferred.

## Security

Never weaken:

- authentication
- authorization
- tenant isolation
- validation
- payment security
- data access controls

For this project, multi-tenant data isolation is mandatory.

## Important

Optimize for:

CORRECTNESS + MINIMUM NECESSARY CONTEXT

Do NOT optimize for minimum context at the expense of understanding the code.