# Car Rental Management System (CarDone)

A SQL Server database and role-based ASP.NET Web Forms application (**CarDone**) for managing vehicle rentals, fleet operations, billing, payments, and branch reporting. It covers the full rental lifecycle from availability search and reservations through vehicle pickup, return inspections, invoicing, settlement, and audit logging.

## Repository structure

| Path | Contents |
| --- | --- |
| [`db/`](db/) | SQL Server schema, fictional seed data, functions, views, stored procedures, triggers, indexes, security roles, and tests |
| [`db/docs/`](db/docs/) | Conceptual EER model, relational schema, and business rules |
| [`web/`](web/) | ASP.NET Web Forms (.NET Framework 4.8) + ADO.NET role-based web application (`CarRental.Web`) |
| [`docs/images/`](docs/images/) | UI design preview images for key application screens |

## Key features

### Database (`db/`)
- Vehicle availability with a 30-minute preparation interval between bookings, category pricing periods, and maintenance windows
- Transactional reservation, pickup, return, invoice, and payment stored procedures with explicit isolation levels and rollback handling
- Rental inspections, odometer validation triggers, damage reports, and soft-delete vehicle retirement
- Reporting views for monthly revenue, rental history, maintenance expenses, indexed revenue summary, relational division, and recursive employee hierarchy
- Least-privilege database roles with permission tests and an `AuditLog` trigger for customer updates and deletions

### Web application (`web/`)
- **Stack:** C#, ASP.NET Web Forms (.NET Framework 4.8), ADO.NET (`System.Data.SqlClient`), SQL Server (no ORM)
- **Database object access:** All writes execute stored procedures (`usp_*`); all queues, directories, previews, reports, and dashboards read through SQL Server views (`vw_*`) and table-valued functions (`fn_*`) using parameterized commands
- **Role-based authentication & authorization:** Salted PBKDF2 password verification (`Microsoft.AspNetCore.Identity.PasswordHasher`), Forms Authentication over HTTPS, role-filtered navigation sidebar, and server-side HTTP `403` guards across four roles:
  - **Branch Administrator:** Executive dashboard (4 reporting views including recursive employee hierarchy), Vehicle Categories CRUD, Pricing Plans CRUD, and filterable Audit Log
  - **Rental Agent:** Parameterized paged Vehicle Search, Customers CRUD, Create Reservation, Vehicle Pickup, and Vehicle Return
  - **Fleet Staff:** Fleet Vehicles CRUD with status badges and inline retirement confirmation
  - **Billing Staff:** Issue Invoice (with live breakdown preview) and Record Payment (cash change calculator and simulated card authorization)
- **Transactional UI feedback:** Dedicated confirmation and rollback notices translating SQL constraint, trigger, and procedure errors into clear user messages

## UI Previews

> Visual layout previews of the CarDone workspace screens (UI design mockups).

### Sign In
![CarDone Sign In](docs/images/login.jpeg)

### Branch Administrator Dashboard
![CarDone Branch Administrator Dashboard](docs/images/dashboard.jpeg)

### Vehicle Search (Rental Agent)
![CarDone Vehicle Search](docs/images/vehicle-search.jpeg)

### Fleet Vehicles (Fleet Staff)
![CarDone Fleet Vehicles](docs/images/fleet-vehicles.jpeg)

### Issue Invoice & Record Payment (Billing Staff)
![CarDone Issue Invoice](docs/images/issue-invoice.jpeg)

![CarDone Record Payment](docs/images/record-payment.jpeg)

### Audit Log (Branch Administrator)
![CarDone Audit Log](docs/images/audit-log.jpeg)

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
