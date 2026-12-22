# CarDone Web Application

C# and ASP.NET Web Forms (.NET Framework 4.8) workspace connected to SQL Server via ADO.NET (`System.Data.SqlClient`). No ORM is used; all data writes call stored procedures and all lists, previews, reports, and dashboards query views and table-valued functions with parameterized commands.

## Prerequisites

- Windows with Visual Studio (including the **ASP.NET and web development** workload, **.NET Framework 4.8** targeting pack, and **IIS Express**)
- SQL Server 2019 or newer initialized with the scripts in [`../db/`](../db/)

## Configuration

Update the `CarRentalDb` connection string in [`CarRental.Web/Web.config`](CarRental.Web/Web.config) if your SQL Server instance or database name differs from the default local demo setting:

```xml
<add name="CarRentalDb"
     providerName="System.Data.SqlClient"
     connectionString="Data Source=localhost;Initial Catalog=CarRentalDemo;Integrated Security=True;Encrypt=True;TrustServerCertificate=True;" />
```

Keep machine-specific credentials and demo account passwords out of source control.

## Build and run

1. Open `web/CarRental.Web.slnx` in Visual Studio.
2. Restore NuGet packages and build the solution from **Developer PowerShell for Visual Studio** inside `web/`:

   ```powershell
   msbuild CarRental.Web.slnx -restore -p:RestorePackagesConfig=true
   ```

3. Set `CarRental.Web` as the startup project, select **IIS Express**, and run (`F5`). Trust the local IIS Express HTTPS certificate if prompted.
4. Open `https://localhost:44326/Login.aspx` (HTTPS is required for the Forms Authentication cookie) and sign in with a locally provisioned employee account.

## Roles and screens

| Role | Screens |
| --- | --- |
| **Branch Administrator** | Dashboard (`Default.aspx`), Vehicle Categories (`VehicleCategories.aspx`), Pricing Plans (`PricingPlans.aspx`), Audit Log (`AuditLog.aspx`) |
| **Rental Agent** | Dashboard (`Default.aspx`), Vehicle Search (`VehicleSearch.aspx`), Customers (`Customers.aspx`), Create Reservation (`CreateReservation.aspx`), Vehicle Pickup & Batch Cancel (`VehiclePickup.aspx`), Vehicle Return (`VehicleReturn.aspx`) |
| **Fleet Staff** | Dashboard (`Default.aspx`), Fleet Vehicles (`FleetVehicles.aspx`), Vehicle Maintenance (`VehicleMaintenance.aspx`) |
| **Billing Staff** | Dashboard (`Default.aspx`), Issue Invoice (`IssueInvoice.aspx`), Record Payment (`RecordPayment.aspx`) |
| **All signed-in roles** | Sign In (`Login.aspx`), Dashboard (`Default.aspx`), About (`About.aspx`), Workspace Help (`Contact.aspx`) |
