# Car Rental Management System

A SQL Server database for managing vehicle rentals, fleet maintenance, billing, and payments. It covers the rental lifecycle from availability and reservations through pickup, return inspections, invoicing, and settlement.

## Repository structure

| Path | Contents |
| --- | --- |
| [`db/`](db/) | SQL Server schema, fictional seed data, functions, views, stored procedures, triggers, indexes, security roles, and tests |
| [`db/docs/`](db/docs/) | Conceptual EER model, relational schema, and business rules |
| [`web/`](web/) | Planned ASP.NET Web Forms application |

## Database features

- Vehicle availability with a preparation interval between bookings, category pricing, and maintenance windows
- Transactional reservation, pickup, return, invoice, and payment workflows
- Rental inspections, odometer tracking, damage reports, and maintenance history
- Reporting views for rental history, revenue, maintenance expenses, and the employee hierarchy
- Four database roles with permission tests and an audit trigger for customer changes

## Run locally

Install SQL Server 2019 or newer and the `sqlcmd` utility. From the repository root, run the following commands in PowerShell against a local SQL Server instance using Windows authentication.

```powershell
cd db
sqlcmd -S localhost -E -C -b -f 65001 -W -s "|" -i 00_run_all.sql
```

The script recreates the database named `CarRentalDemo` on that instance. Use a disposable development database. To use another name, edit `DbName` in [`00_run_all.sql`](db/00_run_all.sql) before running it.

The run creates the schema, loads sample data, installs the database objects, runs the tests, and prints a summary. A successful run ends with `Car Rental database run finished`. Messages labeled `EXPECTED ERROR` come from tests that deliberately exercise rejected operations.

The seed includes fictional employees and role assignments. Application sign-in accounts are provisioned locally when the web application is configured.

## Design

- [Conceptual ER diagram preview](db/docs/eer-diagram.md)
- [Conceptual EER source](db/docs/eer-diagram.mmd)
- [Relational schema](db/docs/relational-schema.mmd)
- [Business rules](db/docs/business-rules.md)
