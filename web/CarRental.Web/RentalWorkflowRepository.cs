using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class PickupReservation
    {
        internal string Status { get; set; }
        internal string CustomerName { get; set; }
        internal string RegistrationPlate { get; set; }
        internal DateTime PlannedPickupAt { get; set; }
        internal DateTime PlannedReturnAt { get; set; }
        internal int CurrentOdometerKm { get; set; }
    }

    internal static class RentalWorkflowRepository
    {
        internal static DataTable ReadConfirmedPickups(int page, int pageSize)
        {
            const string query = @"
SELECT ReservationID, CONCAT(FirstName, N' ', LastName) AS CustomerName,
       RegistrationPlate, PlannedPickupAt, PlannedReturnAt, OperationalStatus, COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_RentalWorkflowQueue
WHERE ReservationStatus = N'CONFIRMED' AND RentalID IS NULL
ORDER BY PlannedPickupAt, ReservationID
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            return ReadQueuePage(query, page, pageSize);
        }

        internal static DataTable ReadQueuePage(string query, int page, int pageSize)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                adapter.SelectCommand.Parameters.Add("@Offset", SqlDbType.BigInt).Value = (long)(page - 1) * pageSize;
                adapter.SelectCommand.Parameters.Add("@PageSize", SqlDbType.Int).Value = pageSize;
                var entries = new DataTable();
                adapter.Fill(entries);
                return entries;
            }
        }

        internal static PickupReservation FindPickup(int reservationId)
        {
            const string query = @"
SELECT ReservationStatus, CONCAT(FirstName, N' ', LastName) AS CustomerName,
       RegistrationPlate, PlannedPickupAt, PlannedReturnAt, CurrentOdometerKm
FROM dbo.vw_RentalWorkflowQueue
WHERE ReservationID = @ReservationID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@ReservationID", SqlDbType.Int).Value = reservationId;
                connection.Open();
                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new PickupReservation
                    {
                        Status = reader.GetString(0),
                        CustomerName = reader.GetString(1),
                        RegistrationPlate = reader.GetString(2),
                        PlannedPickupAt = reader.GetDateTime(3),
                        PlannedReturnAt = reader.GetDateTime(4),
                        CurrentOdometerKm = reader.GetInt32(5)
                    };
                }
            }
        }

        internal static int? StartRental(int reservationId, int employeeId, int odometerKm, decimal fuelPercent,
            DateTime? actualPickupAt, string conditionNotes)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_StartRental", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@ReservationID", SqlDbType.Int).Value = reservationId;
                command.Parameters.Add("@PickupEmployeeID", SqlDbType.Int).Value = employeeId;
                command.Parameters.Add("@PickupOdometerKm", SqlDbType.Int).Value = odometerKm;
                var fuel = command.Parameters.Add("@PickupFuelLevelPercent", SqlDbType.Decimal);
                fuel.Precision = 5;
                fuel.Scale = 2;
                fuel.Value = fuelPercent;
                command.Parameters.Add("@ActualPickupAt", SqlDbType.DateTime2).Value = (object)actualPickupAt ?? DBNull.Value;
                command.Parameters.Add("@ConditionNotes", SqlDbType.NVarChar, 500).Value = (object)conditionNotes ?? DBNull.Value;
                var id = command.Parameters.Add("@RentalID", SqlDbType.Int);
                id.Direction = ParameterDirection.Output;
                var returnCode = command.Parameters.Add("@ReturnCode", SqlDbType.Int);
                returnCode.Direction = ParameterDirection.ReturnValue;

                connection.Open();
                command.ExecuteNonQuery();
                if (returnCode.Value is int code && code == 0 && id.Value is int rentalId && rentalId > 0)
                {
                    return rentalId;
                }

                return null;
            }
        }
    }
}
