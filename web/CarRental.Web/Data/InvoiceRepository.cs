using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal static class InvoiceRepository
    {
        internal static DataTable ReadUninvoicedRentals(int page, int pageSize)
        {
            const string query = @"
SELECT b.RentalID, b.ReservationID, b.RegistrationPlate, b.ActualReturnAt,
       CONCAT(q.FirstName, N' ', q.LastName) AS CustomerName, COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_BillingWorkflowQueue AS b
JOIN dbo.vw_RentalWorkflowQueue AS q ON q.ReservationID = b.ReservationID
WHERE b.InvoiceNumber IS NULL
ORDER BY b.ActualReturnAt DESC, b.RentalID DESC
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            return RentalWorkflowRepository.ReadQueuePage(query, page, pageSize);
        }

        internal static DataTable FindRental(int rentalId)
        {
            const string query = @"
SELECT b.ReservationID, b.RegistrationPlate, b.ActualReturnAt, b.InvoiceNumber, b.IssuedAt, b.FinalTotal, b.PaymentID,
       CONCAT(q.FirstName, N' ', q.LastName) AS CustomerName
FROM dbo.vw_BillingWorkflowQueue AS b
JOIN dbo.vw_RentalWorkflowQueue AS q ON q.ReservationID = b.ReservationID
WHERE b.RentalID = @RentalID;";

            return ReadQueue(query, rentalId);
        }

        internal static DataTable ReadInvoicePreview(int rentalId)
        {
            const string query = @"
SELECT CONCAT(v.Make, N' ', v.Model, N' (', v.ModelYear, N')') AS VehicleName,
       CONCAT(q.FirstName, N' ', q.LastName) AS CustomerName,
       q.ActualPickupAt, q.ReturnOdometerKm - q.PickupOdometerKm AS DistanceDrivenKm,
       q.ReturnFuelLevelPercent - q.PickupFuelLevelPercent AS FuelDifference,
       CONVERT(DECIMAL(23,2), dbo.fn_BillableRentalDays(q.ActualPickupAt, q.ActualReturnAt) * quote.QuotedDailyRate) AS BaseRentalTotal,
       CONVERT(DECIMAL(23,2), COALESCE(quote.ServiceTotal, 0)) AS ServiceTotal
FROM dbo.vw_RentalWorkflowQueue AS q
JOIN dbo.vw_FleetVehicleDirectory AS v ON v.VehicleID = q.VehicleID
CROSS APPLY
(
    SELECT MAX(CASE WHEN ql.ChargeType = N'RENTAL_FEE' THEN ql.UnitPrice END) AS QuotedDailyRate,
           SUM(CASE WHEN ql.ChargeType = N'ADDITIONAL_SERVICE' THEN ql.LineAmount ELSE CONVERT(DECIMAL(23,2), 0) END) AS ServiceTotal
    FROM dbo.fn_ReservationQuoteLines(q.ReservationID) AS ql
) AS quote
WHERE q.RentalID = @RentalID AND q.ActualReturnAt IS NOT NULL;";

            return ReadQueue(query, rentalId);
        }

        private static DataTable ReadQueue(string query, int? rentalId)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                if (rentalId.HasValue)
                {
                    command.Parameters.Add("@RentalID", SqlDbType.Int).Value = rentalId.Value;
                }

                var rentals = new DataTable();
                adapter.Fill(rentals);
                return rentals;
            }
        }

        internal static int? IssueInvoice(int rentalId, decimal? refuelingCost)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_IssueInvoice", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@RentalID", SqlDbType.Int).Value = rentalId;
                var cost = command.Parameters.Add("@RefuelingCost", SqlDbType.Decimal);
                cost.Precision = 12;
                cost.Scale = 2;
                cost.Value = (object)refuelingCost ?? DBNull.Value;
                var invoice = command.Parameters.Add("@InvoiceNumber", SqlDbType.Int);
                invoice.Direction = ParameterDirection.Output;
                var returnCode = command.Parameters.Add("@ReturnCode", SqlDbType.Int);
                returnCode.Direction = ParameterDirection.ReturnValue;

                connection.Open();
                command.ExecuteNonQuery();
                if (returnCode.Value is int code && code == 0 && invoice.Value is int invoiceNumber && invoiceNumber > 0)
                {
                    return invoiceNumber;
                }

                return null;
            }
        }
    }
}
