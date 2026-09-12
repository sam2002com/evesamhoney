---
applyTo: "**/*.dart,**/pubspec.yaml"
description: "Flutter and Dart development instructions"
---

# Flutter / Dart Development Instructions

## Primary Goal

Build production-quality Flutter applications while minimizing unnecessary
context, token usage, file changes, and development time.

Optimize for:

CORRECTNESS + MAINTAINABILITY + MINIMUM NECESSARY CONTEXT

Do not optimize for minimum context at the expense of understanding the code.

---

## Before Making Changes

For simple changes:

- Inspect only the relevant file and nearby dependencies.
- Make the smallest correct change.

For complex changes:

1. Understand the requested behavior.
2. Search the existing implementation.
3. Identify the affected screens, widgets, state management, services,
   repositories, models, and API calls.
4. Identify reusable existing components.
5. Create a concise implementation plan.
6. Implement only the required scope.

Do not scan the entire Flutter project unless necessary.

---

## Flutter Architecture

Follow the existing project architecture.

Before introducing a new architecture, inspect how the project currently handles:

- State management
- Navigation
- API communication
- Dependency injection
- Models
- Repositories
- Services
- Error handling
- Authentication
- Local storage
- Theme/design system

Do not introduce a new architecture merely because you prefer it.

Do not mix architectural patterns unnecessarily.

---

## Widget Development

Prefer:

- Small reusable widgets
- StatelessWidget when state is unnecessary
- StatefulWidget only when local state is appropriate
- Existing shared widgets
- Existing design-system components

Avoid:

- Very large widget classes
- Duplicated UI
- Business logic inside widgets
- Network calls directly inside presentation widgets
- Rebuilding expensive widget trees unnecessarily

Extract reusable widgets when there is a genuine reuse or readability benefit.

Do not create abstractions for one-off code without a clear reason.

---

## State Management

Use the state-management solution already used by the project.

Do not introduce another state-management package unless explicitly requested
or there is a strong architectural reason.

Keep:

UI
  ↓
State / Controller
  ↓
Repository
  ↓
API / Database

Business logic should not be embedded directly in UI widgets.

---

## API and Backend Integration

Reuse the existing API client, repository, authentication,
serialization, error handling, and networking patterns.

Do not create a second HTTP/API abstraction if one already exists.

When modifying an API contract:

1. Inspect the backend contract.
2. Inspect existing Dart models.
3. Update serialization/deserialization.
4. Update repository/service methods.
5. Update state management.
6. Update affected UI.
7. Run relevant tests.

Never assume the API response structure.

---

## Models

Prefer strongly typed Dart models.

Do not use `dynamic` when a proper model can be created.

When changing a model:

- Search for all usages.
- Check serialization/deserialization.
- Check API responses.
- Check local persistence if applicable.
- Check tests.

Avoid breaking existing consumers unnecessarily.

---

## Multi-Tenant Application

This application is multi-tenant.

Tenant isolation is a critical security requirement.

Never:

- Trust tenant IDs supplied by the UI.
- Allow users to access another tenant's records.
- Store tenant-specific state globally without considering user/session changes.
- Assume a record belongs to the current tenant without backend authorization.

The backend must remain authoritative for tenant authorization.

The Flutter application must correctly handle:

- Login
- Logout
- Tenant selection where applicable
- Session expiration
- Token refresh
- User permissions
- Tenant switching

Clear tenant/user-specific cached data when required.

---

## Authentication

Never store sensitive credentials insecurely.

Use the project's existing secure storage/authentication mechanism.

Handle:

- Expired tokens
- Unauthorized responses
- Logout
- Token refresh
- Session expiration
- Permission failures

Do not implement authentication independently inside individual screens.

---

## Navigation

Use the project's existing navigation solution.

Before adding a route:

- Search existing route definitions.
- Follow existing naming conventions.
- Preserve authentication/authorization guards.
- Handle deep links if the project supports them.

Do not create duplicate navigation systems.

---

## Performance

Avoid unnecessary rebuilds.

Pay attention to:

- Large lists
- Images
- Network requests
- Expensive computations
- Animations
- Maps
- Location tracking
- Background operations

For lists, use efficient builders rather than constructing large numbers
of widgets unnecessarily.

Avoid repeated API calls caused by widget rebuilds.

Do not perform expensive synchronous work on the UI thread.

---

## Images

For remote images:

- Follow the project's existing image-loading/caching solution.
- Provide appropriate loading states.
- Provide error states.
- Avoid unnecessarily downloading large images.
- Use appropriate image dimensions/quality where supported.

Do not add another image package if an existing solution is available.

---

## Location Features

This application may capture customer/salesperson locations.

When working with location:

- Follow the existing permission architecture.
- Handle permission denial.
- Handle permission permanently denied.
- Handle location services being disabled.
- Avoid unnecessary continuous GPS usage.
- Respect battery consumption.
- Do not collect location outside the business requirement.

Location data must be transmitted securely and associated with the
correct tenant/user/customer/order.

---

## Forms

For forms:

- Reuse existing validation.
- Validate required fields.
- Display useful validation messages.
- Prevent duplicate submissions.
- Handle loading state.
- Handle API errors.
- Preserve user input when appropriate.

Do not trust client-side validation as a security mechanism.

---

## Booking / Reservation

For booking-related screens:

- Do not calculate authoritative prices only on the client.
- Treat backend availability as authoritative.
- Handle unavailable inventory/amenities.
- Prevent duplicate submissions.
- Display booking status clearly.
- Keep booking, approval, invoice, and payment status conceptually separate.

Follow the existing reservation flow before implementing new booking features.

---

## Payments

Never trust payment amounts supplied by the client.

The backend must calculate and validate:

- Price
- Quantity
- Discount
- Tax
- Total
- Amount paid
- Balance

Flutter should display authoritative values returned by the backend.

Do not store sensitive payment credentials in the Flutter application.

---

## Error Handling

Do not silently ignore errors.

Provide appropriate handling for:

- Network failures
- Authentication failures
- Validation failures
- Server errors
- Timeouts
- Empty responses
- Offline state

Use the project's existing error-handling architecture.

Avoid showing raw technical exceptions to end users.

---

## Loading States

Every asynchronous user operation should have an appropriate state:

- Loading
- Success
- Empty
- Error

Prevent users from accidentally submitting the same operation multiple times.

---

## Testing

When changing functionality:

1. Run the smallest relevant test first.
2. Add/update unit tests where appropriate.
3. Add widget tests for important UI behavior.
4. Add integration tests for important end-to-end flows.
5. Run broader tests only when necessary.

Do not run the entire project test suite for a trivial isolated change
unless required.

---

## Cost / Context Optimization

Use the smallest context necessary to complete the task correctly.

Before reading files:

- Search first.
- Identify relevant files.
- Read only required sections.

Do not:

- Scan the entire repository unnecessarily.
- Read generated files.
- Read build artifacts.
- Read dependencies unnecessarily.
- Re-read unchanged files repeatedly.
- Modify unrelated files.
- Generate unnecessary documentation.

Prefer:

SEARCH → RELEVANT FILES → IMPLEMENT → TEST

rather than:

READ ENTIRE PROJECT → THINK → IMPLEMENT

---

## Dependencies

Before adding a package:

1. Search the project for an existing solution.
2. Check whether Flutter/Dart already provides the required capability.
3. Prefer an existing dependency over adding another package.
4. Add a new dependency only when justified.

Do not add packages for trivial functionality.

---

## Code Quality

Follow Dart/Flutter conventions and the existing project's lint rules.

Prefer:

- Clear names
- Small methods
- Strong typing
- Null safety
- Immutable data where appropriate
- Existing project conventions

Avoid:

- Unnecessary comments
- Dead code
- Duplicate code
- Magic values
- Unused imports
- Unused variables
- `dynamic` without justification
- Large methods
- Large widgets

---

## Changes

Make the smallest correct change.

Do not:

- Rewrite unrelated code.
- Rename unrelated classes.
- Reformat entire files unnecessarily.
- Change architecture unnecessarily.
- Upgrade dependencies unless required.
- Change APIs without checking consumers.

---

## Verification

After implementation:

1. Run formatting where appropriate.
2. Run static analysis.
3. Run relevant tests.
4. Fix errors introduced by the change.
5. Review the final diff.
6. Confirm no unrelated files were changed.

Prefer targeted commands such as:

```bash
flutter analyze
flutter test test/specific_test.dart