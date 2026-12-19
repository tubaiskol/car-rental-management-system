-- R1: Database roles and loginless test users.
CREATE ROLE role_branch_administrator AUTHORIZATION dbo;
CREATE ROLE role_rental_agent AUTHORIZATION dbo;
CREATE ROLE role_fleet_staff AUTHORIZATION dbo;
CREATE ROLE role_billing_staff AUTHORIZATION dbo;
GO

CREATE USER test_branch_administrator WITHOUT LOGIN;
CREATE USER test_rental_agent WITHOUT LOGIN;
CREATE USER test_fleet_staff WITHOUT LOGIN;
CREATE USER test_billing_staff WITHOUT LOGIN;
GO

ALTER ROLE role_branch_administrator ADD MEMBER test_branch_administrator;
ALTER ROLE role_rental_agent ADD MEMBER test_rental_agent;
ALTER ROLE role_fleet_staff ADD MEMBER test_fleet_staff;
ALTER ROLE role_billing_staff ADD MEMBER test_billing_staff;
GO

-- Branch administration: pricing, categories, and management reports.
GRANT EXECUTE ON OBJECT::dbo.usp_SavePricingPlan TO role_branch_administrator;
GRANT EXECUTE ON OBJECT::dbo.usp_SaveVehicleCategory TO role_branch_administrator;
GRANT SELECT ON OBJECT::dbo.vw_MonthlyRevenueByCategory TO role_branch_administrator;
GRANT SELECT ON OBJECT::dbo.vw_VehicleRentalHistory TO role_branch_administrator;
GRANT SELECT ON OBJECT::dbo.vw_MaintenanceExpenseSummary TO role_branch_administrator;
GRANT SELECT ON OBJECT::dbo.vw_InvoicedRevenueByVehicle TO role_branch_administrator;
GRANT SELECT ON OBJECT::dbo.vw_InvoicesWithAllBillingUnits TO role_branch_administrator;
GRANT SELECT ON OBJECT::dbo.vw_EmployeeHierarchy TO role_branch_administrator;
GRANT SELECT ON OBJECT::dbo.vw_MonthlyReservationStatus TO role_branch_administrator;

-- Rental desk: customer changes, booking, handover, return, and quotations.
GRANT EXECUTE ON OBJECT::dbo.usp_SaveCustomer TO role_rental_agent;
GRANT EXECUTE ON OBJECT::dbo.usp_CreateReservation TO role_rental_agent;
GRANT EXECUTE ON OBJECT::dbo.usp_ReturnVehicle TO role_rental_agent;
GRANT EXECUTE ON OBJECT::dbo.usp_BatchCancelReservations TO role_rental_agent;
GRANT EXECUTE ON OBJECT::dbo.usp_SearchAvailableVehicles TO role_rental_agent;
GRANT EXECUTE ON OBJECT::dbo.usp_StartRental TO role_rental_agent;
GRANT SELECT ON OBJECT::dbo.fn_AvailableVehicles TO role_rental_agent;
GRANT SELECT ON OBJECT::dbo.fn_ReservationQuoteLines TO role_rental_agent;
GRANT SELECT ON OBJECT::dbo.vw_FleetVehicleSchedule TO role_rental_agent;

-- Fleet staff: fleet maintenance, vehicle records, and the restricted schedule.
GRANT EXECUTE ON OBJECT::dbo.usp_SaveMaintenance TO role_fleet_staff;
GRANT EXECUTE ON OBJECT::dbo.usp_SaveVehicle TO role_fleet_staff;
GRANT SELECT ON OBJECT::dbo.vw_FleetVehicleSchedule TO role_fleet_staff;
GRANT SELECT ON OBJECT::dbo.vw_VehicleRentalHistory TO role_fleet_staff;
GRANT SELECT ON OBJECT::dbo.vw_MaintenanceExpenseSummary TO role_fleet_staff;

-- Billing desk: issue invoices, record payments, and read billing reports.
GRANT EXECUTE ON OBJECT::dbo.usp_IssueInvoice TO role_billing_staff;
GRANT EXECUTE ON OBJECT::dbo.usp_RecordPayment TO role_billing_staff;
GRANT SELECT ON OBJECT::dbo.vw_InvoicesWithAllBillingUnits TO role_billing_staff;
GRANT SELECT ON OBJECT::dbo.vw_VehicleRentalHistory TO role_billing_staff;
GO

-- Remove general access to authentication data. Operational roles use approved modules.
REVOKE SELECT, INSERT, UPDATE, DELETE ON OBJECT::dbo.EmployeeAccount FROM public;

DENY SELECT, INSERT, UPDATE, DELETE ON OBJECT::dbo.EmployeeAccount
TO role_branch_administrator, role_rental_agent, role_fleet_staff, role_billing_staff;

DENY SELECT, INSERT, UPDATE, DELETE ON OBJECT::dbo.Customer
TO role_branch_administrator, role_rental_agent, role_fleet_staff, role_billing_staff;

DENY SELECT, INSERT, UPDATE, DELETE ON OBJECT::dbo.CustomerPhone
TO role_branch_administrator, role_rental_agent, role_fleet_staff, role_billing_staff;

DENY SELECT, INSERT, UPDATE, DELETE ON OBJECT::dbo.DriverLicense
TO role_branch_administrator, role_rental_agent, role_fleet_staff, role_billing_staff;

DENY SELECT, INSERT, UPDATE, DELETE ON OBJECT::dbo.AuditLog
TO role_rental_agent, role_fleet_staff, role_billing_staff;
GO
