using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal static class AuditLogRepository
    {
        internal static DataTable ReadTableNames()
        {
            const string query = @"
SELECT DISTINCT TableName
FROM dbo.vw_ApplicationAuditLog
ORDER BY TableName;";

            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                var tableNames = new DataTable();
                adapter.Fill(tableNames);
                return tableNames;
            }
        }

        internal static DataTable ReadEntries(string tableName, string actionType, DateTime? fromDate, DateTime? untilDate)
        {
            const string query = @"
SELECT AuditLogID, TableName, RecordKey, ActionType, OldValues, NewValues, ChangedAt, ChangedBy
FROM dbo.vw_ApplicationAuditLog
WHERE (@TableName IS NULL OR TableName = @TableName)
  AND (@ActionType IS NULL OR ActionType = @ActionType)
  AND (@FromDate IS NULL OR ChangedAt >= @FromDate)
  AND (@UntilDate IS NULL OR ChangedAt < @UntilDate)
ORDER BY ChangedAt DESC, AuditLogID DESC;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                command.Parameters.Add("@TableName", SqlDbType.NVarChar, 128).Value = (object)tableName ?? DBNull.Value;
                command.Parameters.Add("@ActionType", SqlDbType.NVarChar, 6).Value = (object)actionType ?? DBNull.Value;
                command.Parameters.Add("@FromDate", SqlDbType.DateTime2).Value = (object)fromDate ?? DBNull.Value;
                command.Parameters.Add("@UntilDate", SqlDbType.DateTime2).Value = (object)untilDate ?? DBNull.Value;

                var entries = new DataTable();
                adapter.Fill(entries);
                return entries;
            }
        }
    }
}
