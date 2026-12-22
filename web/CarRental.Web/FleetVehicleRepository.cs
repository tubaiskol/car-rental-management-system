using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;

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
        internal static DataTable ReadPage(int pageNumber, int pageSize, string searchText = null)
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
WHERE (@SearchLike IS NULL
       OR RegistrationPlate LIKE @SearchLike ESCAPE N'\'
       OR Make LIKE @SearchLike ESCAPE N'\'
       OR Model LIKE @SearchLike ESCAPE N'\'
       OR CONCAT(Make, N' ', Model, N' ', ModelYear) LIKE @SearchLike ESCAPE N'\'
       OR CategoryName LIKE @SearchLike ESCAPE N'\'
       OR OperationalStatus LIKE @SearchLike ESCAPE N'\'
       OR CASE OperationalStatus
              WHEN N'ACTIVE' THEN N'Active'
              WHEN N'OUT_OF_SERVICE' THEN N'Out of service'
              WHEN N'RETIRED' THEN N'Retired'
          END LIKE @SearchLike ESCAPE N'\'
       OR (@ExactId IS NOT NULL AND VehicleID = @ExactId))
ORDER BY VehicleID DESC
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            var trimmed = string.IsNullOrWhiteSpace(searchText) ? null : searchText.Trim();
            string likePattern = null;
            int? exactId = null;
            if (trimmed != null)
            {
                var escaped = trimmed.Replace(@"\", @"\\").Replace("%", @"\%").Replace("_", @"\_").Replace("[", @"\[");
                likePattern = "%" + escaped + "%";
                var idCandidate = trimmed.StartsWith("#", StringComparison.Ordinal) ? trimmed.Substring(1) : trimmed;
                if (int.TryParse(idCandidate, NumberStyles.None, CultureInfo.InvariantCulture, out var parsedId) && parsedId > 0)
                {
                    exactId = parsedId;
                }
            }

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                command.Parameters.Add("@SearchLike", SqlDbType.NVarChar, 260).Value = (object)likePattern ?? DBNull.Value;
                command.Parameters.Add("@ExactId", SqlDbType.Int).Value = (object)exactId ?? DBNull.Value;
                command.Parameters.Add("@Offset", SqlDbType.BigInt).Value = (long)(pageNumber - 1) * pageSize;
                command.Parameters.Add("@PageSize", SqlDbType.Int).Value = pageSize;
                var vehicles = new DataTable();
                adapter.Fill(vehicles);
                return vehicles;
            }
        }

        internal static DataTable ReadCategories()
        {
            const string directoryQuery = @"
SELECT VehicleCategoryID, CategoryName
FROM dbo.vw_VehicleCategoryDirectory
ORDER BY CategoryName, VehicleCategoryID;";

            const string fleetFallbackQuery = @"
SELECT DISTINCT VehicleCategoryID, CategoryName
FROM dbo.vw_FleetVehicleDirectory
ORDER BY CategoryName, VehicleCategoryID;";

            try
            {
                using (var connection = DBConnection.CreateConnection())
                using (var adapter = new SqlDataAdapter(directoryQuery, connection))
                {
                    var categories = new DataTable();
                    adapter.Fill(categories);
                    return categories;
                }
            }
            catch (SqlException exception) when (exception.Number == 229)
            {
                using (var connection = DBConnection.CreateConnection())
                using (var adapter = new SqlDataAdapter(fleetFallbackQuery, connection))
                {
                    var categories = new DataTable();
                    adapter.Fill(categories);
                    return categories;
                }
            }
        }

        internal static bool CategoryExists(int categoryId)
        {
            const string directoryQuery = @"
SELECT TOP (1) 1
FROM dbo.vw_VehicleCategoryDirectory
WHERE VehicleCategoryID = @VehicleCategoryID;";

            const string fleetFallbackQuery = @"
SELECT TOP (1) 1
FROM dbo.vw_FleetVehicleDirectory
WHERE VehicleCategoryID = @VehicleCategoryID;";

            try
            {
                return HasMatchingCategory(directoryQuery, categoryId);
            }
            catch (SqlException exception) when (exception.Number == 229)
            {
                return HasMatchingCategory(fleetFallbackQuery, categoryId);
            }
        }

        private static bool HasMatchingCategory(string query, int categoryId)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@VehicleCategoryID", SqlDbType.Int).Value = categoryId;
                connection.Open();
                return command.ExecuteScalar() != null;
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
