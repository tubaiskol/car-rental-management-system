using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class FleetVehicleDetails
    {
        internal int CategoryId { get; set; }
        internal string CategoryName { get; set; }
        internal string RegistrationPlate { get; set; }
        internal string Make { get; set; }
        internal string Model { get; set; }
        internal short ModelYear { get; set; }
        internal int? OdometerKm { get; set; }
        internal string OperationalStatus { get; set; }
    }

    internal static class FleetVehicleRepository
    {
        internal static DataTable ReadPage(int pageNumber, int pageSize)
        {
            const string query = @"
SELECT VehicleID, RegistrationPlate, Make, Model, ModelYear, CategoryName,
       CASE OperationalStatus
           WHEN N'ACTIVE' THEN N'Active'
           WHEN N'OUT_OF_SERVICE' THEN N'Out of service'
           WHEN N'RETIRED' THEN N'Retired'
       END AS StatusLabel,
       COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_FleetVehicleDirectory
ORDER BY VehicleID DESC
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                command.Parameters.Add("@Offset", SqlDbType.BigInt).Value = (long)(pageNumber - 1) * pageSize;
                command.Parameters.Add("@PageSize", SqlDbType.Int).Value = pageSize;
                var vehicles = new DataTable();
                adapter.Fill(vehicles);
                return vehicles;
            }
        }

        internal static DataTable ReadCategorySuggestions()
        {
            const string query = @"
SELECT DISTINCT VehicleCategoryID, CategoryName
FROM dbo.vw_FleetVehicleDirectory
ORDER BY CategoryName, VehicleCategoryID;";

            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                var categories = new DataTable();
                adapter.Fill(categories);
                return categories;
            }
        }

        internal static FleetVehicleDetails Find(int vehicleId)
        {
            const string query = @"
SELECT VehicleCategoryID, CategoryName, RegistrationPlate, Make, Model, ModelYear, OperationalStatus
FROM dbo.vw_FleetVehicleDirectory
WHERE VehicleID = @VehicleID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@VehicleID", SqlDbType.Int).Value = vehicleId;
                connection.Open();

                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new FleetVehicleDetails
                    {
                        CategoryId = reader.GetInt32(0),
                        CategoryName = reader.GetString(1),
                        RegistrationPlate = reader.GetString(2),
                        Make = reader.GetString(3),
                        Model = reader.GetString(4),
                        ModelYear = reader.GetInt16(5),
                        OperationalStatus = reader.GetString(6).Trim().ToUpperInvariant()
                    };
                }
            }
        }

        internal static int Save(string operation, int? vehicleId, FleetVehicleDetails details)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_SaveVehicle", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Operation", SqlDbType.NVarChar, 10).Value = operation;
                var id = command.Parameters.Add("@VehicleID", SqlDbType.Int);
                id.Direction = ParameterDirection.InputOutput;
                id.Value = (object)vehicleId ?? DBNull.Value;

                if (details != null)
                {
                    command.Parameters.Add("@VehicleCategoryID", SqlDbType.Int).Value = details.CategoryId;
                    command.Parameters.Add("@RegistrationPlate", SqlDbType.NVarChar, 20).Value = details.RegistrationPlate;
                    command.Parameters.Add("@Make", SqlDbType.NVarChar, 60).Value = details.Make;
                    command.Parameters.Add("@Model", SqlDbType.NVarChar, 60).Value = details.Model;
                    command.Parameters.Add("@ModelYear", SqlDbType.SmallInt).Value = details.ModelYear;
                    command.Parameters.Add("@CurrentOdometerKm", SqlDbType.Int).Value = (object)details.OdometerKm ?? DBNull.Value;
                    command.Parameters.Add("@OperationalStatus", SqlDbType.NVarChar, 20).Value = details.OperationalStatus;
                }

                connection.Open();
                command.ExecuteNonQuery();
                return (int)id.Value;
            }
        }
    }
}
