using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal static class ReservationRepository
    {
        internal static DataTable ReadActiveVehicles()
        {
            const string query = @"
SELECT VehicleID, RegistrationPlate, Make, Model, ModelYear, CategoryName
FROM dbo.vw_FleetVehicleDirectory
WHERE OperationalStatus = N'ACTIVE'
ORDER BY Make, Model, RegistrationPlate;";
            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                var vehicles = new DataTable();
                adapter.Fill(vehicles);
                return vehicles;
            }
        }

        internal static DataTable ReadVehicleSummary(int vehicleId, DateTime pickupAt, DateTime returnAt)
        {
            const string query = @"
SELECT v.Make, v.Model, v.ModelYear, v.RegistrationPlate, v.CategoryName,
       q.BillableDays, q.BaseRentalEstimate
FROM dbo.vw_FleetVehicleDirectory AS v
OUTER APPLY
(
    SELECT BillableDays, BaseRentalEstimate
    FROM dbo.fn_AvailableVehicles(@PickupAt, @ReturnAt, v.VehicleCategoryID)
    WHERE VehicleID = v.VehicleID
) AS q
WHERE v.VehicleID = @VehicleID;";
            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                adapter.SelectCommand.Parameters.Add("@VehicleID", SqlDbType.Int).Value = vehicleId;
                adapter.SelectCommand.Parameters.Add("@PickupAt", SqlDbType.DateTime2).Value = pickupAt;
                adapter.SelectCommand.Parameters.Add("@ReturnAt", SqlDbType.DateTime2).Value = returnAt;
                var results = new DataTable();
                adapter.Fill(results);
                return results;
            }
        }

        internal static int? Create(int customerId, int vehicleId, DateTime pickupAt, DateTime returnAt, string servicesJson)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_CreateReservation", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@CustomerID", SqlDbType.Int).Value = customerId;
                command.Parameters.Add("@VehicleID", SqlDbType.Int).Value = vehicleId;
                command.Parameters.Add("@PlannedPickupAt", SqlDbType.DateTime2).Value = pickupAt;
                command.Parameters.Add("@PlannedReturnAt", SqlDbType.DateTime2).Value = returnAt;
                command.Parameters.Add("@ServiceSelectionsJson", SqlDbType.NVarChar, -1).Value = servicesJson;
                var id = command.Parameters.Add("@ReservationID", SqlDbType.Int);
                id.Direction = ParameterDirection.Output;
                var returnCode = command.Parameters.Add("@ReturnCode", SqlDbType.Int);
                returnCode.Direction = ParameterDirection.ReturnValue;

                connection.Open();
                command.ExecuteNonQuery();
                if (returnCode.Value is int code && code == 0 && id.Value is int reservationId && reservationId > 0)
                {
                    return reservationId;
                }

                return null;
            }
        }
    }
}
