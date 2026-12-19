SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
GO

-- Unique clustered index required by V4.
CREATE UNIQUE CLUSTERED INDEX CUX_vw_InvoicedRevenueByVehicle_VehicleID
ON dbo.vw_InvoicedRevenueByVehicle (VehicleID);
GO

-- I1: Composite, covering index for checking a vehicle's booking window.
CREATE NONCLUSTERED INDEX IX_Reservation_Vehicle_PlannedPickupAt
ON dbo.Reservation (VehicleID, PlannedPickupAt)
INCLUDE (PlannedReturnAt, ReservationStatus);
GO

-- I2: Cover the date-range payment total and the reservation join used in revenue reports.
CREATE NONCLUSTERED INDEX IX_Payment_PaidAt_Reporting
ON dbo.Payment (PaidAt)
INCLUDE (ReservationID, PaidAmount);
GO

-- I3: Keep open-rental searches on the small subset of rentals still out.
CREATE NONCLUSTERED INDEX IX_Rental_Open_ActualPickupAt
ON dbo.Rental (ActualPickupAt)
INCLUDE (ReservationID, PickupEmployeeID, ActualReturnAt)
WHERE ActualReturnAt IS NULL;
GO

-- I4: Index the vehicle foreign key for maintenance joins and date-window checks.
CREATE NONCLUSTERED INDEX IX_VehicleMaintenance_Vehicle_PlannedStartAt
ON dbo.VehicleMaintenance (VehicleID, PlannedStartAt)
INCLUDE (PlannedEndAt, ActualEndAt, ServiceCost);
GO

-- I5: Seek a category's price periods during availability and pricing checks.
CREATE NONCLUSTERED INDEX IX_PricingPlan_Category_RateStartDate
ON dbo.PricingPlan (VehicleCategoryID, RateStartDate)
INCLUDE (RateEndDate, DailyRate);
GO
