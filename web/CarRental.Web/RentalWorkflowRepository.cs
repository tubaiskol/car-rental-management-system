using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class PickupReservation
    {
        internal int CustomerId { get; set; }
        internal string Status { get; set; }
        internal string CustomerName { get; set; }
        internal string RegistrationPlate { get; set; }
        internal DateTime PlannedPickupAt { get; set; }
        internal DateTime PlannedReturnAt { get; set; }
        internal int CurrentOdometerKm { get; set; }
        internal string LicenseNumber { get; set; }
        internal DateTime? LicenseIssueDate { get; set; }
        internal DateTime? LicenseExpiryDate { get; set; }
    }

    internal sealed class PickupBucketCounts
    {
        internal int AllCount { get; set; }
        internal int OverdueCount { get; set; }
        internal int TodayCount { get; set; }
        internal int UpcomingCount { get; set; }
    }

    internal static class RentalWorkflowRepository
    {
        internal static PickupBucketCounts ReadPickupBucketCounts(DateTime now)
        {
            const string query = @"
SELECT COUNT(*) AS AllCount,
       SUM(CASE WHEN PlannedPickupAt < @Now THEN 1 ELSE 0 END) AS OverdueCount,
       SUM(CASE WHEN PlannedPickupAt >= @Now AND PlannedPickupAt < @TomorrowStart THEN 1 ELSE 0 END) AS TodayCount,
       SUM(CASE WHEN PlannedPickupAt >= @TomorrowStart THEN 1 ELSE 0 END) AS UpcomingCount
FROM dbo.vw_RentalWorkflowQueue
WHERE ReservationStatus = N'CONFIRMED' AND RentalID IS NULL;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@Now", SqlDbType.DateTime2).Value = now;
                command.Parameters.Add("@TomorrowStart", SqlDbType.DateTime2).Value = now.Date.AddDays(1);
                connection.Open();
                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return new PickupBucketCounts();
                    }

                    return new PickupBucketCounts
                    {
                        AllCount = reader.IsDBNull(0) ? 0 : reader.GetInt32(0),
                        OverdueCount = reader.IsDBNull(1) ? 0 : reader.GetInt32(1),
                        TodayCount = reader.IsDBNull(2) ? 0 : reader.GetInt32(2),
                        UpcomingCount = reader.IsDBNull(3) ? 0 : reader.GetInt32(3)
                    };
                }
            }
        }

        internal static DataTable ReadConfirmedPickups(int page, int pageSize, string bucket, string searchText, DateTime now)
        {
            const string query = @"
SELECT q.ReservationID, CONCAT(q.FirstName, N' ', q.LastName) AS CustomerName,
       q.RegistrationPlate, q.PlannedPickupAt, q.PlannedReturnAt, q.OperationalStatus,
       c.LicenseNumber, c.IssueDate AS LicenseIssueDate, c.ExpiryDate AS LicenseExpiryDate,
       COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_RentalWorkflowQueue AS q
LEFT JOIN dbo.vw_CustomerDirectory AS c ON c.CustomerID = q.CustomerID
WHERE q.ReservationStatus = N'CONFIRMED' AND q.RentalID IS NULL
  AND (
      @Bucket = N'all'
      OR (@Bucket = N'overdue' AND q.PlannedPickupAt < @Now)
      OR (@Bucket = N'today' AND q.PlannedPickupAt >= @Now AND q.PlannedPickupAt < @TomorrowStart)
      OR (@Bucket = N'upcoming' AND q.PlannedPickupAt >= @TomorrowStart)
  )
  AND (
      @SearchLike IS NULL
      OR CONCAT(q.FirstName, N' ', q.LastName) LIKE @SearchLike ESCAPE N'\'
      OR q.RegistrationPlate LIKE @SearchLike ESCAPE N'\'
      OR (@ExactId IS NOT NULL AND q.ReservationID = @ExactId)
  )
ORDER BY q.PlannedPickupAt, q.ReservationID
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            var normalizedBucket = bucket == "overdue" || bucket == "today" || bucket == "upcoming" ? bucket : "all";
            var trimmed = string.IsNullOrWhiteSpace(searchText) ? null : searchText.Trim();
            string likePattern = null;
            int? exactId = null;
            if (trimmed != null)
            {
                var escaped = trimmed.Replace(@"\", @"\\").Replace("%", @"\%").Replace("_", @"\_").Replace("[", @"\[");
                likePattern = "%" + escaped + "%";
                var idCandidate = trimmed.StartsWith("#", StringComparison.Ordinal) ? trimmed.Substring(1) : trimmed;
                if (int.TryParse(idCandidate, System.Globalization.NumberStyles.None, System.Globalization.CultureInfo.InvariantCulture, out var parsedId) && parsedId > 0)
                {
                    exactId = parsedId;
                }
            }

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                command.Parameters.Add("@Bucket", SqlDbType.NVarChar, 12).Value = normalizedBucket;
                command.Parameters.Add("@Now", SqlDbType.DateTime2).Value = now;
                command.Parameters.Add("@TomorrowStart", SqlDbType.DateTime2).Value = now.Date.AddDays(1);
                command.Parameters.Add("@SearchLike", SqlDbType.NVarChar, 150).Value = (object)likePattern ?? DBNull.Value;
                command.Parameters.Add("@ExactId", SqlDbType.Int).Value = (object)exactId ?? DBNull.Value;
                command.Parameters.Add("@Offset", SqlDbType.BigInt).Value = (long)(page - 1) * pageSize;
                command.Parameters.Add("@PageSize", SqlDbType.Int).Value = pageSize;
                var entries = new DataTable();
                adapter.Fill(entries);
                return entries;
            }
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
SELECT q.CustomerID, q.ReservationStatus, CONCAT(q.FirstName, N' ', q.LastName) AS CustomerName,
       q.RegistrationPlate, q.PlannedPickupAt, q.PlannedReturnAt, q.CurrentOdometerKm,
       c.LicenseNumber, c.IssueDate, c.ExpiryDate
FROM dbo.vw_RentalWorkflowQueue AS q
LEFT JOIN dbo.vw_CustomerDirectory AS c ON c.CustomerID = q.CustomerID
WHERE q.ReservationID = @ReservationID;";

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
                        CustomerId = reader.GetInt32(0),
                        Status = reader.GetString(1),
                        CustomerName = reader.GetString(2),
                        RegistrationPlate = reader.GetString(3),
                        PlannedPickupAt = reader.GetDateTime(4),
                        PlannedReturnAt = reader.GetDateTime(5),
                        CurrentOdometerKm = reader.GetInt32(6),
                        LicenseNumber = reader.IsDBNull(7) ? null : reader.GetString(7),
                        LicenseIssueDate = reader.IsDBNull(8) ? (DateTime?)null : reader.GetDateTime(8),
                        LicenseExpiryDate = reader.IsDBNull(9) ? (DateTime?)null : reader.GetDateTime(9)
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

        internal static int? BatchCancelReservations(System.Collections.Generic.IReadOnlyCollection<int> reservationIds)
        {
            var json = "[" + string.Join(",", reservationIds) + "]";
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_BatchCancelReservations", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@ReservationIdsJson", SqlDbType.NVarChar, -1).Value = json;
                var cancelledCount = command.Parameters.Add("@CancelledCount", SqlDbType.Int);
                cancelledCount.Direction = ParameterDirection.Output;
                var returnCode = command.Parameters.Add("@ReturnCode", SqlDbType.Int);
                returnCode.Direction = ParameterDirection.ReturnValue;

                connection.Open();
                command.ExecuteNonQuery();
                if (returnCode.Value is int code && code == 0 && cancelledCount.Value is int count && count > 0)
                {
                    return count;
                }

                return null;
            }
        }
    }
}
