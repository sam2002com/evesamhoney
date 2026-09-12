---
applyTo: "**/backend/**/*"
description: "Backend development instructions for the multi-tenant sales, booking, inventory, invoicing and payment system"
---

# Backend Development Instructions

## Primary Goal

Build secure, maintainable, production-quality backend functionality.

Optimize for:

CORRECTNESS + SECURITY + MINIMUM NECESSARY CONTEXT

Do not sacrifice correctness to reduce context or token usage.

---

# 1. Understand Before Changing

For every non-trivial task:

1. Identify the relevant module.
2. Search for existing implementations.
3. Inspect related services, controllers, repositories, models and tests.
4. Identify dependencies.
5. Make a concise implementation plan.
6. Implement only the required scope.

Do not scan the entire backend unless necessary.

Do not modify unrelated modules.

---

# 2. Reuse Existing Architecture

Before creating anything new, search for existing:

- Controllers
- Services
- Repositories
- Models
- DTOs
- Validators
- Middleware
- Authentication
- Authorization
- Error handling
- Logging
- Database access
- Pagination
- File storage
- Notification services

Reuse existing functionality whenever possible.

Do not create duplicate services or abstractions.

Follow existing project conventions.

---

# 3. Multi-Tenancy

This is a MULTI-TENANT system.

Tenant isolation is a critical security requirement.

Every tenant-owned resource must be associated with the correct tenant.

Examples:

- Users
- Salespeople
- Customers
- Products
- Brands
- Sites
- Orders
- Reservations
- Amenities
- Activities
- Itineraries
- Invoices
- Payments
- Locations

Never allow one tenant to access another tenant's data.

Never trust a tenant ID supplied by the client.

Determine tenant context from the authenticated user/session/token
or the established tenant-resolution mechanism.

Every query involving tenant-owned data must enforce tenant isolation.

Do not rely only on frontend filtering.

---

# 4. Authorization

Authentication answers:

"Who is the user?"

Authorization answers:

"Can this user perform this action?"

Always enforce both where required.

Check:

- Tenant
- User
- Role
- Permission
- Resource ownership
- Resource state

Do not assume that hiding a UI button provides security.

Backend authorization is mandatory.

---

# 5. API Design

Follow the existing API conventions.

Before creating an endpoint:

1. Search for similar endpoints.
2. Follow existing URL conventions.
3. Follow existing request/response patterns.
4. Reuse authentication middleware.
5. Reuse validation.
6. Reuse error handling.

Do not create duplicate endpoints.

Validate all incoming data.

Never trust:

- Prices
- Tenant IDs
- User IDs
- Permissions
- Payment amounts
- Resource ownership
- Status transitions

---

# 6. Business Logic

Business logic belongs in appropriate backend services/domain layers,
not directly inside controllers.

Prefer:

Controller
    ↓
Validation
    ↓
Service
    ↓
Repository
    ↓
Database

Controllers should remain thin.

Services should contain business rules.

Repositories should handle persistence according to the existing
architecture.

---

# 7. Sales

The system supports salespeople who visit customers and take orders.

Maintain clear separation between:

- Salesperson
- Customer
- Visit
- Location
- Product
- Brand
- Order
- Order items
- Payment

Do not duplicate customer records unnecessarily.

Support repeat customers.

Customer identity should be resolved using existing customer identifiers
and business rules rather than creating a new customer for every order.

---

# 8. Orders

Orders should maintain:

- Customer
- Salesperson
- Tenant
- Location
- Order date/time
- Items
- Quantities
- Prices
- Discounts where applicable
- Taxes where applicable
- Total
- Status
- Payment status

Never trust totals supplied by the client.

Calculate authoritative totals on the backend.

Validate product availability and pricing.

---

# 9. Location Tracking

When a business operation requires location capture:

- Validate location data.
- Associate it with the correct tenant.
- Associate it with the correct user/customer/order/event.
- Store timestamp.
- Preserve accuracy metadata where available.
- Do not accept arbitrary ownership identifiers from the client.

Do not collect or store unnecessary location information.

---

# 10. Booking / Reservation

The system supports:

- Site booking
- Package reservation
- Amenity booking
- Activities
- Itineraries

Reuse the existing reservation architecture.

Do not create a second independent booking system.

Booking availability must be validated on the backend.

Prevent:

- Double booking
- Capacity violations
- Invalid dates
- Invalid durations
- Invalid tenant access
- Invalid status transitions

---

# 11. Booking Status

Keep these concepts separate:

Booking status
Approval status
Invoice status
Payment status

Do not combine all of them into one status field.

Example:

Booking:

DRAFT
SUBMITTED
CONFIRMED
CANCELLED

Approval:

PENDING
APPROVED
REJECTED

Payment:

UNPAID
PARTIALLY_PAID
PAID
REFUNDED

Follow the existing project's exact status model where one exists.

---

# 12. Pricing

The backend is the authoritative pricing engine.

Never trust:

- Unit price from Flutter
- Total price from Flutter
- Discount from Flutter
- Tax from Flutter

The backend must calculate:

quantity
×
unit price
+
tax
-
discount
=
total

Pricing should use the appropriate product/amenity/package pricing
configuration stored in the database.

---

# 13. Invoicing

Invoices must be linked to the appropriate:

- Tenant
- Customer
- Order/reservation
- Invoice items

Maintain:

- Invoice number
- Invoice date
- Subtotal
- Discount
- Tax
- Total
- Amount paid
- Balance
- Status

Do not duplicate invoice calculation logic in multiple places.

---

# 14. Payments

Payment records must be independent from booking/order status.

Record:

- Amount
- Payment method
- Reference
- Date/time
- User
- Tenant
- Related order/invoice/reservation

Never mark a payment as confirmed merely because a payment request
was initiated.

Payment confirmation must follow the project's payment architecture.

---

# 15. Transactions

Use database transactions for operations that must succeed or fail together.

Examples:

Creating an order and order items.

Creating an invoice and invoice items.

Recording payment and updating appropriate balances.

Creating a booking while reserving limited capacity.

Do not introduce partial state accidentally.

---

# 16. Concurrency

Pay special attention to race conditions involving:

- Inventory
- Product quantities
- Booking availability
- Amenity capacity
- Payments
- Order numbers
- Invoice numbers

Do not assume two requests cannot arrive simultaneously.

Use the existing database transaction/locking strategy.

---

# 17. Validation

Validate at the API boundary.

Then enforce critical business rules in the service/domain layer.

Never rely solely on Flutter validation.

Examples:

- Required fields
- Valid dates
- Valid quantities
- Valid IDs
- Ownership
- Tenant access
- Capacity
- Availability
- Status transitions

---

# 18. Error Handling

Use the existing error-handling architecture.

Errors should be:

- Consistent
- Meaningful
- Safe
- Appropriate for the API

Do not expose:

- SQL errors
- Stack traces
- Secrets
- Internal implementation details

to normal clients.

---

# 19. Database Access

Follow the existing ORM/query architecture.

Do not introduce another ORM/query library without justification.

Avoid N+1 queries.

Use pagination for large collections.

Avoid loading unnecessary columns/relationships.

Use appropriate indexes.

---

# 20. Testing

For every meaningful backend change:

1. Add/update unit tests where appropriate.
2. Add integration/API tests where appropriate.
3. Test authorization.
4. Test tenant isolation.
5. Test invalid input.
6. Test important business rules.

For multi-tenant functionality ALWAYS consider:

Tenant A
    ↓
must NOT access
    ↓
Tenant B

---

# 21. Cost and Context Optimization

Use the smallest context necessary.

Prefer:

SEARCH
→ RELEVANT FILES
→ IMPLEMENT
→ TEST

Do not:

- Read the entire repository unnecessarily.
- Read generated code.
- Read build artifacts.
- Read dependencies unnecessarily.
- Re-read unchanged files.
- Modify unrelated modules.
- Rewrite existing services unnecessarily.

Before creating a new service, search for an existing one.

Before creating a new endpoint, search for a similar endpoint.

Before creating a new model, search for an existing model.

---

# 22. Dependencies

Do not add packages unless necessary.

Before adding a dependency:

1. Search the project.
2. Check whether an existing package solves the problem.
3. Check whether the framework already supports it.
4. Add the dependency only when justified.

---

# 23. API Contract Changes

Before changing an API response/request:

Search for all consumers.

Check:

- Flutter
- Admin portal
- Other backend modules
- Tests
- Integrations

Do not silently break existing clients.

---

# 24. Database Migrations

Never manually modify production schema without using
the project's migration mechanism.

Every schema change must have an appropriate migration.

Consider:

- Existing production data
- Existing records
- Nullability
- Defaults
- Indexes
- Foreign keys
- Rollback strategy

Do not delete or rename production columns without understanding
their existing usage.

---

# 25. Logging

Log meaningful business/system events.

Do not log:

- Passwords
- Tokens
- Payment credentials
- Sensitive personal information unnecessarily

Use the existing logging framework.

---

# 26. Final Verification

After implementation:

1. Run formatting if appropriate.
2. Run static analysis.
3. Run targeted tests.
4. Review changed files.
5. Review database migrations.
6. Check tenant isolation.
7. Check authorization.
8. Check API compatibility.

Keep the final response concise.

Report:

- Changes made
- Files changed
- Tests run
- Migration created
- Remaining issues