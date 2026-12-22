# Car Rental Management System (CarDone)

A SQL Server database and role-based ASP.NET Web Forms application (**CarDone**) for managing vehicle rentals, fleet maintenance, billing, payments, and branch analytics. It covers the full rental lifecycle from availability search and reservations through vehicle pickup, atomic batch cancellation, return inspections, invoicing, settlement, and audit logging.

## Repository structure

| Path | Contents |
| --- | --- |
| [`db/`](db/) | SQL Server schema, fictional seed data, functions, views, stored procedures, triggers, indexes, security roles, and tests |
| [`db/docs/`](db/docs/) | Conceptual EER model, relational schema, and business rules |
| [`web/`](web/) | ASP.NET Web Forms (.NET Framework 4.8) + ADO.NET role-based web application (`CarRental.Web`) |
| [`docs/images/`](docs/images/) | Live application screenshots across all four employee roles |

## Key features

### Database (`db/`)
- Vehicle availability with a 30-minute preparation interval between bookings, category pricing periods, and maintenance windows
- Transactional stored procedures for customer management, reservations, atomic batch cancellation, pickups, returns, maintenance visits, invoicing, and payments with explicit isolation levels and rollback handling
- Rental inspections, odometer validation triggers, damage reports, derived invoice totals, and soft-delete vehicle retirement
- Reporting views for monthly revenue, vehicle rental history & turnaround, maintenance expenses, indexed per-vehicle revenue, relational-division full-breakdown invoices, fleet schedules, monthly reservation statuses, and recursive employee hierarchy
- Least-privilege database roles with permission tests and an `AuditLog` trigger for customer updates and deletions

### Web application (`web/`)
- **Stack:** C#, ASP.NET Web Forms (.NET Framework 4.8), ADO.NET (`System.Data.SqlClient`), SQL Server — no ORM and zero external charting or date-picker libraries
- **Full database-object architecture:** Every write executes a SQL Server stored procedure (`usp_*`); every directory, queue, preview, report, and dashboard reads exclusively through SQL Server views (`vw_*`) and table-valued functions (`fn_*`) using parameterized commands
- **Role-based authentication & authorization:** Salted PBKDF2 password verification (`Microsoft.AspNetCore.Identity.PasswordHasher`), Forms Authentication over HTTPS, role-filtered navigation sidebar, navbar quick search, CSRF protection (`ViewStateUserKey`), and server-side HTTP `403` guards across four roles:
  - **Branch Administrator:** Executive dashboard (monthly revenue bar chart, maintenance expense trend, interactive employee hierarchy tree, reservation statuses donut, top revenue vehicles), Vehicle Categories CRUD, Pricing Plans CRUD, and filterable Audit Log
  - **Rental Agent:** Rental desk KPI strip & 4-panel analytics dashboard, instant-load Vehicle Search with quick date presets and real fleet photos, Customers CRUD, Create Reservation with live quote & service selector, Vehicle Pickup with license readiness badges & atomic batch cancellation, and Vehicle Return
  - **Fleet Staff:** Fleet status & maintenance analytics dashboard with recent vehicle rental turnaround history, Fleet Vehicles CRUD with category selector and soft-delete retirement, and Vehicle Maintenance CRUD (schedule, update, complete, and delete service visits)
  - **Billing Staff:** Settlement status & monthly collections analytics dashboard with full-breakdown invoices, Issue Invoice with live line-item preview, and Record Payment with live cash change calculator and simulated card authorization
- **Consistent UX & transactional feedback:** Unified English date/time pickers and formatting across all screens, server-side search and pagination on all directories/queues, and dedicated confirmation and rollback notices translating SQL constraint, trigger, and procedure errors into clear messages

## Application Screenshots

### Sign In
Full-bleed fleet backdrop with translucent employee sign-in card and password visibility toggle.

![CarDone Sign In](docs/images/login.png)

### Role-Based Access Control (HTTP 403)
Server-side role guard blocking direct URL navigation to restricted modules (e.g., Billing Staff attempting to open Fleet Vehicles).

![Access Denied HTTP 403](docs/images/access-denied.png)

---

### Branch Administrator

#### Branch Overview Dashboard
Monthly revenue, maintenance expenses, searchable employee hierarchy tree with role scopes, reservation status breakdown, and top revenue vehicles.

![Branch Administrator Dashboard](docs/images/admin-dashboard.png)

#### Vehicle Categories
Representative fleet photography per category with create, edit, and safeguarded delete actions.

![Vehicle Categories](docs/images/vehicle-categories.png)

---

### Rental Agent

#### Rental Desk Dashboard & Analytics
Actionable KPI strip (pending pickups, overdue pickups, open rentals, valid licenses) paired with pipeline, category demand, monthly booking activity, and customer license readiness charts.

![Rental Agent Dashboard](docs/images/rental-dashboard.png)

![Rental Desk Analytics Charts](docs/images/rental-analytics.png)

#### Vehicle Search
Pre-loaded availability window with quick date-range presets, custom English date/time pickers, category/rate filters, real vehicle photography, and live daily & trip estimates.

![Vehicle Search](docs/images/vehicle-search.png)

#### Vehicle Pickup & Atomic Batch Cancellation
5-step rental workflow bar, Overdue/Today/Upcoming tabs, server-wide search, driver's license validity badges, and checkbox selection for atomic batch cancellation.

![Vehicle Pickup](docs/images/vehicle-pickup.png)

---

### Fleet Staff

#### Fleet Vehicles
Server-searchable vehicle register with real model photos, operational status badges, category dropdown, and inline retirement workflow.

![Fleet Vehicles](docs/images/fleet-vehicles.png)

#### Vehicle Maintenance
Schedule, filter, update, complete, and delete fleet service visits backed by maintenance views and transactional procedures.

![Vehicle Maintenance](docs/images/vehicle-maintenance.png)

---

### Billing Staff

#### Billing Dashboard
Settlement status breakdown, monthly collections bar chart, and relational-division full-breakdown invoices combining daily rental, optional services, and refueling charges.

![Billing Staff Dashboard](docs/images/billing-dashboard.png)

#### Record Payment
Unpaid invoices queue with selected invoice summary, fixed full-payment enforcement, live cash change calculation, and simulated card mode.

![Record Payment](docs/images/record-payment.png)

---

## Run locally

### 1. Create the SQL Server database

Install SQL Server 2019 or newer and the `sqlcmd` utility. From the repository root, run the following commands in PowerShell against a local SQL Server instance using Windows authentication:

```powershell
cd db
sqlcmd -S localhost -E -C -b -f 65001 -W -s "|" -i 00_run_all.sql
```

The script recreates the database named `CarRentalDemo` on that instance. Use a disposable development database. To use another name, edit `DbName` in [`db/00_run_all.sql`](db/00_run_all.sql) before running it.

The seed includes fictional employees and role assignments. Provision local employee sign-in hashes in `dbo.EmployeeAccount` before signing in through the web application.

### 2. Run the web application

See [`web/README.md`](web/README.md) for Visual Studio requirements, connection string configuration (`CarRentalDb`), NuGet package restore, and IIS Express startup instructions.

## Design

- [Conceptual ER diagram preview](db/docs/eer-diagram.md)
- [Conceptual EER source](db/docs/eer-diagram.mmd)
- [Relational schema](db/docs/relational-schema.mmd)
- [Business rules](db/docs/business-rules.md)
