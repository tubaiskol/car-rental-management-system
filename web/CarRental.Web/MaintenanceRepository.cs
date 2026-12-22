using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;

namespace CarRental.Web
{
    internal sealed class MaintenanceDetails
    {
        internal int MaintenanceId { get; set; }
        internal int VehicleId { get; set; }
        internal string RegistrationPlate { get; set; }
        internal string Reason { get; set; }
        internal DateTime PlannedStartAt { get; set; }
        internal DateTime PlannedEndAt { get; set; }
        internal DateTime? ActualEndAt { get; set; }
        internal decimal? ServiceCost { get; set; }
        internal int? DamageReportId { get; set; }
    }

    internal sealed class MaintenanceStatusCounts
    {
        internal int AllCount { get; set; }
        internal int OpenCount { get; set; }
        internal int CompletedCount { get; set; }
    }

    internal static class MaintenanceRepository
    {
        internal static MaintenanceStatusCounts ReadStatusCounts()
        {
            const string query = @"
SELECT COUNT(*) AS AllCount,
       SUM(CASE WHEN ActualEndAt IS NULL THEN 1 ELSE 0 END) AS OpenCount,
       SUM(CASE WHEN ActualEndAt IS NOT NULL THEN 1 ELSE 0 END) AS CompletedCount
FROM dbo.vw_MaintenanceDirectory;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                connection.Open();
                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return new MaintenanceStatusCounts();
                    }

                    return new MaintenanceStatusCounts
                    {
                        AllCount = reader.IsDBNull(0) ? 0 : reader.GetInt32(0),
                        OpenCount = reader.IsDBNull(1) ? 0 : reader.GetInt32(1),
                        CompletedCount = reader.IsDBNull(2) ? 0 : reader.GetInt32(2)
                    };
                }
            }
        }

        internal static DataTable ReadPage(int pageNumber, int pageSize, string statusFilter, string searchText)
        {
            const string query = @"
SELECT VehicleMaintenanceID, VehicleID, RegistrationPlate, Reason,
       PlannedStartAt, PlannedEndAt, ActualEndAt, ServiceCost,
       COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_MaintenanceDirectory
WHERE (
          @Status = N'all'
          OR (@Status = N'open' AND ActualEndAt IS NULL)
          OR (@Status = N'completed' AND ActualEndAt IS NOT NULL)
      )
  AND (
          @SearchLike IS NULL
          OR RegistrationPlate LIKE @SearchLike ESCAPE N'\'
          OR Reason LIKE @SearchLike ESCAPE N'\'
          OR (@ExactId IS NOT NULL AND (VehicleMaintenanceID = @ExactId OR VehicleID = @ExactId))
      )
ORDER BY CASE WHEN ActualEndAt IS NULL THEN 0 ELSE 1 END,
         PlannedStartAt DESC,
         VehicleMaintenanceID DESC
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            var normalizedStatus = statusFilter == "open" || statusFilter == "completed" ? statusFilter : "all";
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
                command.Parameters.Add("@Status", SqlDbType.NVarChar, 12).Value = normalizedStatus;
                command.Parameters.Add("@SearchLike", SqlDbType.NVarChar, 260).Value = (object)likePattern ?? DBNull.Value;
                command.Parameters.Add("@ExactId", SqlDbType.Int).Value = (object)exactId ?? DBNull.Value;
                command.Parameters.Add("@Offset", SqlDbType.BigInt).Value = (long)(pageNumber - 1) * pageSize;
                command.Parameters.Add("@PageSize", SqlDbType.Int).Value = pageSize;
                var visits = new DataTable();
                adapter.Fill(visits);
                return visits;
            }
        }

        internal static DataTable ReadVehicleChoices()
        {
            const string query = @"
SELECT VehicleID,
       CONCAT(RegistrationPlate, N' ', NCHAR(183), N' ', Make, N' ', Model, N' (', ModelYear, N')') AS DisplayName
FROM dbo.vw_FleetVehicleDirectory
WHERE OperationalStatus <> N'RETIRED'
ORDER BY RegistrationPlate, VehicleID;";

            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                var vehicles = new DataTable();
                adapter.Fill(vehicles);
                return vehicles;
            }
        }

        internal static bool VehicleExists(int vehicleId)
        {
            const string query = @"
SELECT TOP (1) 1
FROM dbo.vw_FleetVehicleDirectory
WHERE VehicleID = @VehicleID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@VehicleID", SqlDbType.Int).Value = vehicleId;
                connection.Open();
                return command.ExecuteScalar() != null;
            }
        }

        internal static MaintenanceDetails Find(int maintenanceId)
        {
            const string query = @"
SELECT VehicleMaintenanceID, VehicleID, RegistrationPlate, Reason,
       PlannedStartAt, PlannedEndAt, ActualEndAt, ServiceCost
FROM dbo.vw_MaintenanceDirectory
WHERE VehicleMaintenanceID = @VehicleMaintenanceID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@VehicleMaintenanceID", SqlDbType.Int).Value = maintenanceId;
                connection.Open();

                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new MaintenanceDetails
                    {
                        MaintenanceId = reader.GetInt32(0),
                        VehicleId = reader.GetInt32(1),
                        RegistrationPlate = reader.GetString(2),
                        Reason = reader.GetString(3),
                        PlannedStartAt = reader.GetDateTime(4),
                        PlannedEndAt = reader.GetDateTime(5),
                        ActualEndAt = reader.IsDBNull(6) ? (DateTime?)null : reader.GetDateTime(6),
                        ServiceCost = reader.IsDBNull(7) ? (decimal?)null : reader.GetDecimal(7)
                    };
                }
            }
        }

        internal static int Save(string operation, int? maintenanceId, MaintenanceDetails details)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_SaveMaintenance", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Operation", SqlDbType.NVarChar, 10).Value = operation;
                var id = command.Parameters.Add("@VehicleMaintenanceID", SqlDbType.Int);
                id.Direction = ParameterDirection.InputOutput;
                id.Value = (object)maintenanceId ?? DBNull.Value;

                if (details != null)
                {
                    command.Parameters.Add("@VehicleID", SqlDbType.Int).Value =
                        details.VehicleId > 0 ? (object)details.VehicleId : DBNull.Value;
                    command.Parameters.Add("@Reason", SqlDbType.NVarChar, 250).Value =
                        (object)details.Reason ?? DBNull.Value;
                    command.Parameters.Add("@PlannedStartAt", SqlDbType.DateTime2).Value =
                        details.PlannedStartAt != default ? (object)details.PlannedStartAt : DBNull.Value;
                    command.Parameters.Add("@PlannedEndAt", SqlDbType.DateTime2).Value =
                        details.PlannedEndAt != default ? (object)details.PlannedEndAt : DBNull.Value;
                    command.Parameters.Add("@ActualEndAt", SqlDbType.DateTime2).Value =
                        (object)details.ActualEndAt ?? DBNull.Value;
                    var cost = command.Parameters.Add("@ServiceCost", SqlDbType.Decimal);
                    cost.Precision = 12;
                    cost.Scale = 2;
                    cost.Value = (object)details.ServiceCost ?? DBNull.Value;
                    command.Parameters.Add("@DamageReportID", SqlDbType.Int).Value =
                        (object)details.DamageReportId ?? DBNull.Value;
                }

                connection.Open();
                command.ExecuteNonQuery();
                return (int)id.Value;
            }
        }
    }
}
