---
applyTo: "**/*.php"
description: "Custom PHP backend instructions for a secure multi-tenant sales, booking, invoicing and payment system"
---

# Custom PHP Backend Instructions

## 1. PRIMARY OBJECTIVE

Build secure, maintainable and production-quality PHP backend code.

Priority:

1. Correctness
2. Security
3. Multi-tenant isolation
4. Data integrity
5. Maintainability
6. Performance
7. Minimum necessary context

Make the smallest correct change.

Do not modify unrelated code.

---

# 2. IMPORTANT: UNDERSTAND THE EXISTING FRAMEWORK

This is a CUSTOM PHP framework/application.

Do NOT assume:

- Laravel
- Symfony
- CodeIgniter
- WordPress
- Doctrine
- Eloquent
- Any ORM
- Any specific dependency injection container
- Any specific routing framework

Before implementing anything, inspect the existing architecture.

Identify:

- Routing
- Controllers
- Services
- Models
- Repositories
- Database access
- Authentication
- Authorization
- Validation
- Configuration
- Error handling
- Logging
- Sessions
- Middleware
- API response format

Follow the existing architecture.

Do not introduce Laravel/Symfony patterns unless explicitly requested.

---

# 3. BEFORE CODING

For simple tasks:

1. Search for the relevant functionality.
2. Read the relevant files.
3. Make the smallest required change.

For complex tasks:

1. Understand the requirement.
2. Search the repository.
3. Identify the existing business flow.
4. Identify affected files.
5. Trace dependencies.
6. Reuse existing functionality.
7. Create a short plan.
8. Implement.
9. Test.

Do not scan the entire repository unnecessarily.

---

# 4. COST / CONTEXT OPTIMIZATION

IMPORTANT.

Use minimum necessary context.

Preferred workflow:

SEARCH
→ IDENTIFY RELEVANT FILES
→ READ RELEVANT CODE
→ PLAN
→ IMPLEMENT
→ TEST

Do NOT:

- Read the entire repository.
- Read vendor directories.
- Read generated files.
- Read cache files.
- Read logs unless debugging requires them.
- Read unrelated modules.
- Re-read unchanged files.
- Rewrite working code.

Before creating:

- Controller → SEARCH
- Service → SEARCH
- Repository → SEARCH
- Model → SEARCH
- API endpoint → SEARCH
- Database query → SEARCH
- Utility → SEARCH

Reuse existing implementations.

---

# 5. ARCHITECTURE

Follow the existing architecture.

Where the existing project supports these layers, prefer:

Request
 ↓
Router
 ↓
Controller
 ↓
Service
 ↓
Repository/Data Access
 ↓
Database

Do not force this structure onto code that uses a different established
architecture.

The existing architecture takes precedence.

---

# 6. CONTROLLERS

Controllers should coordinate requests and responses.

Avoid putting large business processes inside controllers.

Business logic should live in the existing appropriate layer.

Do not create new layers simply to satisfy this instruction if the
existing architecture has another established pattern.

---

# 7. SERVICES

Before creating a service:

SEARCH THE CODEBASE.

Reuse existing services.

Do not create:

OrderService2
BookingServiceNew
CustomerManagerNew

when an existing implementation can be extended.

---

# 8. DATABASE ACCESS

Identify how the existing application accesses the database.

Possible existing approaches include:

- PDO
- mysqli
- Custom database wrapper
- Query builder
- Custom ORM
- Repository classes
- Raw SQL

USE THE EXISTING APPROACH.

Do not introduce another database abstraction without explicit approval.

---

# 9. SQL SECURITY

All database queries must use parameterized queries.

Never concatenate user input directly into SQL.

Bad:

$sql = "SELECT * FROM users WHERE id = " . $_GET['id'];

Good:

$stmt = $pdo->prepare(
    "SELECT * FROM users WHERE id = :id"
);

$stmt->execute([
    'id' => $id
]);

Never weaken SQL injection protection.

---

# 10. MULTI-TENANCY — CRITICAL

This system is MULTI-TENANT.

Tenant isolation is mandatory.

Tenant-owned entities include:

- Users
- Salespeople
- Customers
- Brands
- Products
- Orders
- Order items
- Sites
- Packages
- Amenities
- Activities
- Reservations
- Itineraries
- Invoices
- Payments
- Locations

Every tenant-owned record must belong to the correct tenant.

NEVER trust tenant_id supplied by Flutter.

Determine tenant context from the authenticated user/session/token or
the existing tenant-resolution mechanism.

---

# 11. TENANT QUERY RULE

Every query involving tenant-owned data must enforce tenant isolation.

Never do:

SELECT *
FROM orders
WHERE id = ?

without verifying tenant ownership.

Prefer the existing project's tenant-aware query pattern.

Conceptually:

SELECT *
FROM orders
WHERE id = ?
AND tenant_id = ?

Tenant A MUST NEVER access Tenant B data.

---

# 12. TENANT CONTEXT

Identify how the existing system determines:

- Current user
- Current tenant
- User roles
- Permissions

Use that mechanism.

Do not create a second tenant-resolution mechanism.

Be especially careful with:

- Background jobs
- CLI commands
- Scheduled tasks
- Reports
- Exports
- Admin functions
- API endpoints

---

# 13. AUTHENTICATION

Use the existing authentication system.

Do not implement separate authentication logic inside individual
controllers.

Never log:

- Passwords
- Tokens
- Session secrets
- API keys
- Payment credentials

---

# 14. AUTHORIZATION

Authentication:

"Who are you?"

Authorization:

"What are you allowed to do?"

Always verify authorization for protected operations.

Consider:

- User
- Tenant
- Role
- Permission
- Resource ownership
- Resource status

Do not rely on Flutter for authorization.

---

# 15. INPUT VALIDATION

Validate all external input.

Sources include:

- POST
- GET
- PUT/PATCH
- JSON bodies
- Headers
- File uploads
- Query parameters
- CLI arguments

Never assume client-side validation is sufficient.

---

# 16. API

Follow the existing API format.

Before creating or modifying an endpoint:

1. Search existing routes.
2. Search similar controllers.
3. Search API response structures.
4. Search Flutter consumers.
5. Preserve compatibility where possible.

Do not create duplicate endpoints.

---

# 17. API RESPONSES

Follow the existing response format.

Do not introduce a second response structure.

For example, if the project already uses:

{
    "success": true,
    "data": {},
    "message": ""
}

continue using it.

Do not change all API responses merely to implement one feature.

---

# 18. CUSTOMERS

Customers are reusable entities.

The system must support repeat customers.

Do NOT create a new customer for every order.

When receiving an order:

1. Identify the customer.
2. Verify tenant ownership.
3. Reuse the existing customer where appropriate.
4. Create a new customer only when necessary.

---

# 19. SALESPERSONS

Salespeople belong to a tenant.

Verify:

- Tenant
- User
- Permissions
- Customer access
- Order access

Never trust salesperson_id supplied by the client.

---

# 20. PRODUCTS AND BRANDS

Maintain the appropriate relationship:

Tenant
 ↓
Brand
 ↓
Product
 ↓
Order Item

Verify tenant ownership.

Do not allow a product belonging to Tenant A to be used in Tenant B's
order.

---

# 21. ORDERS

Orders may contain:

- Tenant
- Customer
- Salesperson
- Location
- Date/time
- Products
- Quantities
- Prices
- Discounts
- Taxes
- Total
- Status
- Payment status

The backend is authoritative.

Never trust totals calculated by Flutter.

---

# 22. ORDER PRICING

Calculate authoritative pricing on the backend.

Never trust client-provided:

- Unit price
- Subtotal
- Discount
- Tax
- Total

Verify product belongs to the current tenant.

---

# 23. CUSTOMER LOCATION

When an order or visit captures location, store only what the business
requires.

Possible fields:

- Latitude
- Longitude
- Accuracy
- Timestamp
- Salesperson
- Customer
- Order/Visit
- Tenant

Validate ownership.

Do not allow arbitrary tenant/customer/order relationships.

---

# 24. BOOKINGS

The system may contain:

- Sites
- Packages
- Amenities
- Activities
- Reservations
- Itineraries

Use the existing booking architecture.

Do not create separate unrelated booking implementations.

---

# 25. BOOKING AVAILABILITY

Availability must be determined by the backend.

Validate:

- Tenant
- Site
- Package
- Amenity
- Activity
- Date
- Number of days
- Capacity
- Existing reservations

Prevent double booking.

---

# 26. BOOKING STATUS

Keep these concepts separate:

Booking Status
Approval Status
Invoice Status
Payment Status

Do not combine them into one generic status field.

Follow existing project conventions.

---

# 27. ITINERARIES

When activities are added to a booking:

- Validate activity exists.
- Validate tenant ownership.
- Validate availability.
- Validate dates.
- Validate duration.
- Check conflicts.
- Calculate charges on the backend.

Never trust activity pricing supplied by Flutter.

---

# 28. INVOICING

Invoices must use backend-authoritative values.

Maintain appropriate relationships between:

Tenant
Customer
Order/Reservation
Invoice
Invoice Items
Payments

Do not duplicate invoice calculation logic.

---

# 29. PAYMENTS

Never trust payment status supplied by Flutter.

Payment records should contain appropriate:

- Tenant
- Customer
- Invoice
- Order/Reservation
- Amount
- Currency
- Payment method
- Reference
- Timestamp
- Status

Payment confirmation must come from the trusted payment process.

Do not mark a payment successful merely because a payment request
was created.

---

# 30. TRANSACTIONS

Use database transactions for operations that must succeed or fail
together.

Examples:

Create Order
+
Create Order Items

Create Booking
+
Reserve Capacity

Create Invoice
+
Create Invoice Items

Record Payment
+
Update Financial State

Do not leave partial data.

---

# 31. CONCURRENCY

Consider concurrent requests for:

- Inventory
- Booking capacity
- Amenity capacity
- Payments
- Invoice numbers
- Order numbers

Do not assume requests execute sequentially.

Use the existing database transaction and locking mechanisms.

---

# 32. DATABASE MIGRATIONS

Identify the project's existing migration system.

If one exists, ALWAYS use it.

Never manually modify production schema.

Before changing a table:

1. Search all usages.
2. Search relationships.
3. Check existing data.
4. Check indexes.
5. Create migration.
6. Test migration.
7. Verify compatibility.

Avoid destructive changes unless explicitly required.

---

# 33. DATA INTEGRITY

Use database constraints where appropriate:

- Foreign keys
- Unique constraints
- Not-null constraints
- Check constraints where supported
- Appropriate indexes

Do not rely entirely on PHP validation for critical integrity rules.

---

# 34. MONEY

Use the existing project's correct money representation.

Do not use floating-point arithmetic for financial calculations unless
the existing architecture explicitly requires it.

Backend calculations must be authoritative.

---

# 35. DATES AND TIME

Follow one existing timezone strategy.

Be consistent for:

- Orders
- Bookings
- Payments
- Invoices
- Visits
- Locations
- Activities

Do not introduce a second timezone convention.

---

# 36. PERFORMANCE

Avoid:

- N+1 queries
- Unbounded queries
- Repeated database calls
- Loading unnecessary records
- Loading unnecessary columns

Use pagination for large datasets.

Use indexes based on actual query patterns.

Do not introduce complex caching without a clear requirement.

---

# 37. BACKGROUND PROCESSING

If the system has:

- Cron jobs
- Queue workers
- Scheduled tasks
- CLI commands

ensure tenant context is explicitly handled.

Never accidentally process Tenant A data while operating under Tenant B.

---

# 38. LOGGING

Use the existing logging system.

Log useful operational events.

Never log:

- Passwords
- Tokens
- Secrets
- Payment credentials
- Sensitive data unnecessarily

---

# 39. FILE UPLOADS

If the backend handles uploads:

- Validate file type.
- Validate file size.
- Do not trust client MIME type alone.
- Generate safe filenames.
- Store files according to existing architecture.
- Prevent executable uploads where inappropriate.

---

# 40. PHP CODE QUALITY

Follow:

- Existing PHP version
- Existing coding style
- PSR standards where already used
- Existing naming conventions
- Existing error handling

Do not introduce syntax unsupported by the project's PHP version.

Before using a modern PHP feature, check the project's PHP version.

---

# 41. DEPENDENCIES

Before adding Composer packages:

1. Search composer.json.
2. Search the codebase.
3. Check whether the existing framework already provides the feature.
4. Check existing utilities.
5. Add a dependency only when necessary.

Avoid unnecessary dependencies.

---

# 42. TESTING

After meaningful changes:

1. Run the smallest relevant test.
2. Test normal behavior.
3. Test invalid input.
4. Test authorization.
5. Test tenant isolation.
6. Test important business rules.

Always consider:

Tenant A → allowed
Tenant A → forbidden from Tenant B

---

# 43. DEBUGGING

When a test or request fails:

1. Read the actual error.
2. Identify the root cause.
3. Inspect only the relevant code.
4. Make one focused change.
5. Run the relevant test again.

Do not make many speculative changes simultaneously.

---

# 44. GIT / CHANGES

Keep changes focused.

Do not:

- Reformat unrelated files.
- Rename unrelated classes.
- Rewrite working modules.
- Upgrade dependencies unnecessarily.
- Modify unrelated database tables.

Review the final diff.

---

# 45. FINAL VERIFICATION

Before finishing:

- Check syntax.
- Run relevant tests.
- Check database changes.
- Check tenant isolation.
- Check authorization.
- Check API compatibility.
- Review changed files.
- Review final diff.

Final response should be concise:

### Changed
- ...

### Files
- ...

### Tests
- ...

### Remaining
- ...

# Project Structure

## Backend

The backend is a custom PHP application.

Backend root:

`/backend/`

When working on backend functionality, start searching inside:

`/backend/`

Important backend directories may include:

- `/backend/api/` — API endpoints
- `/backend/controllers/` — Controllers
- `/backend/services/` — Business logic
- `/backend/models/` — Models
- `/backend/repositories/` — Database/data access
- `/backend/config/` — Configuration
- `/backend/middleware/` — Authentication/authorization
- `/backend/routes/` — Routes
- `/backend/helpers/` — Shared utilities

IMPORTANT:

Do not assume these directories exist.

First inspect `/backend/` and follow the actual project structure.

Do not search the entire repository when a task is clearly backend-related.

---

# Database

The database is used by the custom PHP backend.

Database-related files are located under:

`/backend/database/`

Possible locations include:

- `/backend/database/`
- `/backend/database/migrations/`
- `/backend/config/database.php`
- `/backend/config/`
- `/backend/models/`
- `/backend/repositories/`

IMPORTANT:

Before changing database code:

1. Find the database configuration.
2. Identify the database engine.
3. Identify the database access layer.
4. Find the relevant table/model.
5. Find existing migrations/schema definitions.
6. Search for code using the affected table.

Do not assume the database structure.

---

# Database Connection

The database connection configuration is located in:

`/backend/config/`

Find the actual database configuration before making database changes.

Do not expose or modify:

- Database passwords
- API keys
- Secrets
- Production credentials

Never commit credentials to source control.

---

# Database Schema

Before creating a new table:

1. Search existing tables/models.
2. Search migrations.
3. Search SQL files.
4. Search repositories.
5. Search PHP code referencing the entity.

Reuse existing tables and relationships when appropriate.

Do not create duplicate tables.

---

# Backend + Database Workflow

For backend tasks involving data:

1. Start in `/backend/`.
2. Find the relevant endpoint/controller.
3. Trace the service/business logic.
4. Find the model/repository/database access.
5. Inspect the relevant database table/schema.
6. Implement the smallest required change.
7. Test the backend functionality.

Preferred flow:

API
 ↓
Controller
 ↓
Service
 ↓
Repository/Data Access
 ↓
Database

Follow the actual architecture if it differs.

---

# Search Scope

When the task is backend-related:

START HERE:

`C:\xampp\htdocs\laquete_tours`

When the task is database-related:

START HERE:

`on the page look for fetchValue_query for single row or fetchValue_array for multiple rows`

Then expand the search only when necessary.

Do NOT start by reading the entire project.

Do NOT read:

- `vendor/`
- `node_modules/`
- build output
- generated files
- cache
- logs

unless specifically required for debugging.

---

# Flutter

Flutter is separate from the PHP backend.

Flutter location:

`C:\Users\Admin\StudioProjects\laquetesafaris\`

When working on Flutter UI/application logic, start in:

`C:\Users\Admin\StudioProjects\laquetesafaris\bin`

When working on API endpoint, start in:

`C:\Users\Admin\StudioProjects\laquetesafaris\appi`

Do not inspect backend files unless the task requires API integration.


---

# Admin/Web Portal

The backend portal is located at:

`C:\xampp\htdocs\laquete_tours\`

When working on the backend portal, start there.

---

# Project Structure Summary

`C:\xampp\htdocs\laquete_tours\dashboard.php`
→ Has left menu and calls pages requested by act a GET request 

`C:\xampp\htdocs\laquete_tours\appi`
→ API end point

`C:\xampp\htdocs\laquete_tours\include\dbinfo.inc.php`
→ Database settings

`C:\xampp\htdocs\laquete_tours\include\admin.func.php`
→ Functions called by pages

`C:\xampp\htdocs\laquete_tours\settings`
→ Pages where files that are called by dashboard to build page are

`.github/`
→ Copilot instructions 



Always verify these paths exist before relying on them.