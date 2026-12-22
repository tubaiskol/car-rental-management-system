using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class ReturnReceipt
    {
        internal DateTime ReturnedAt { get; set; }
        internal int DistanceKm { get; set; }
        internal decimal FuelShortfall { get; set; }
        internal int? DamageReportId { get; set; }
    }

    internal static class RentalReturnRepository
    {
        internal static DataTable ReadOpenRentals(int page, int pageSize)
        {
            const string query = @"
SELECT RentalID, CONCAT(FirstName, N' ', LastName) AS CustomerName,
       RegistrationPlate, ActualPickupAt, PlannedReturnAt, COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_RentalWorkflowQueue
WHERE RentalID IS NOT NULL AND ActualReturnAt IS NULL
ORDER BY PlannedReturnAt, RentalID
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            return RentalWorkflowRepository.ReadQueuePage(query, page, pageSize);
        }

        internal static DataTable FindRental(int rentalId)
        {
            const string query = @"
SELECT CONCAT(FirstName, N' ', LastName) AS CustomerName, RegistrationPlate,
       ActualPickupAt, PlannedReturnAt, ActualReturnAt, PickupOdometerKm, PickupFuelLevelPercent
FROM dbo.vw_RentalWorkflowQueue
WHERE RentalID = @RentalID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                command.Parameters.Add("@RentalID", SqlDbType.Int).Value = rentalId;
                var rental = new DataTable();
                adapter.Fill(rental);
                return rental;
            }
        }

        internal static ReturnReceipt RecordReturn(int rentalId, int employeeId, int odometerKm, decimal fuelPercent,
            DateTime? returnedAt, string conditionNotes, string damageDescription)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_ReturnVehicle", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@RentalID", SqlDbType.Int).Value = rentalId;
                command.Parameters.Add("@ReturnEmployeeID", SqlDbType.Int).Value = employeeId;
                command.Parameters.Add("@ReturnOdometerKm", SqlDbType.Int).Value = odometerKm;
                var fuel = command.Parameters.Add("@ReturnFuelLevelPercent", SqlDbType.Decimal);
                fuel.Precision = 5;
                fuel.Scale = 2;
                fuel.Value = fuelPercent;
                command.Parameters.Add("@ActualReturnAt", SqlDbType.DateTime2).Value = (object)returnedAt ?? DBNull.Value;
                command.Parameters.Add("@ConditionNotes", SqlDbType.NVarChar, 500).Value = (object)conditionNotes ?? DBNull.Value;
                command.Parameters.Add("@DamageDescription", SqlDbType.NVarChar, 1000).Value = (object)damageDescription ?? DBNull.Value;

                connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    if (!reader.Read() || reader.GetInt32(reader.GetOrdinal("RentalID")) != rentalId)
                    {
                        return null;
                    }

                    var damageId = reader.GetOrdinal("DamageReportID");
                    return new ReturnReceipt
                    {
                        ReturnedAt = reader.GetDateTime(reader.GetOrdinal("ActualReturnAt")),
                        DistanceKm = reader.GetInt32(reader.GetOrdinal("DistanceDrivenKm")),
                        FuelShortfall = reader.GetDecimal(reader.GetOrdinal("FuelShortfallPercentagePoints")),
                        DamageReportId = reader.IsDBNull(damageId) ? (int?)null : reader.GetInt32(damageId)
                    };
                }
            }
        }
    }
}
