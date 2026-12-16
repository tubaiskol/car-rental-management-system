# Car Rental Management System

An individual academic project focused on relational database design and database-driven web application development.

The system models the full vehicle rental lifecycle, from reservations and pickup/return inspections to maintenance, billing and payments.

## Project status

| Area | Status |
| --- | --- |
| Conceptual design — EER model and business rules | Completed |
| Logical schema, normalization and SQL Server implementation | In development |
| Role-based ASP.NET Web Forms application | Planned |

The implementation and setup instructions will be added as the SQL and application work is completed. This repository currently contains the design documentation, not a runnable application.

## Technology stack

- **Design:** EER modelling, Mermaid
- **Planned database:** Microsoft SQL Server, T-SQL
- **Planned application:** C#, ASP.NET Web Forms, .NET Framework, HTML/CSS

## System scope

- Customer profiles and driver's licenses
- Vehicle categories, fleet management and pricing plans
- Reservations, rentals, pickup and return inspections
- Optional services, damage reports and maintenance records
- Invoices and payments
- Employee responsibilities and supervision

## Database design

The conceptual model contains **18 entities** and **25 documented business rules**.

- [EER diagram — GitHub-compatible preview](docs/eer-diagram.md)
- [Original EER model — Mermaid source](docs/eer-diagram.mmd)
- [Business rules](docs/business-rules.md)

## Repository structure

```text
docs/           EER modelling, business rules and database design documentation
sql/            SQL Server schema, programmability, security and test scripts
src/            ASP.NET Web Forms application
screenshots/    Application previews
results/        Database test and query verification outputs
```

## Development roadmap

1. Map the EER model to a relational schema and document normalization.
2. Implement the SQL Server database, data, views, functions, stored procedures, triggers, indexes and security controls.
3. Verify database constraints, transactional workflows and query performance.
4. Develop the role-based Web Forms application, including CRUD, reporting, search and audit functionality.
5. Document setup instructions and add application screenshots.

## Author

Tuba İşkol — Individual academic project, Marmara University.
