using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class CustomerDetails
    {
        internal string FirstName { get; set; }
        internal string LastName { get; set; }
        internal string Email { get; set; }
        internal string PhoneNumbers { get; set; }
        internal string LicenseNumber { get; set; }
        internal DateTime? LicenseIssueDate { get; set; }
        internal DateTime? LicenseExpiryDate { get; set; }
    }

    internal static class CustomerRepository
    {
        internal static DataTable ReadPage(int pageNumber, int pageSize, string searchText = null)
        {
            const string query = @"
SELECT CustomerID, FirstName, LastName, Email, PhoneNumbers, LicenseNumber, COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_CustomerDirectory
WHERE (@SearchLike IS NULL
       OR CONCAT(FirstName, N' ', LastName) LIKE @SearchLike ESCAPE N'\'
       OR Email LIKE @SearchLike ESCAPE N'\'
       OR COALESCE(PhoneNumbers, N'') LIKE @SearchLike ESCAPE N'\'
       OR COALESCE(LicenseNumber, N'') LIKE @SearchLike ESCAPE N'\'
       OR (@ExactId IS NOT NULL AND CustomerID = @ExactId))
ORDER BY CustomerID DESC
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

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
                command.Parameters.Add("@SearchLike", SqlDbType.NVarChar, 260).Value = (object)likePattern ?? DBNull.Value;
                command.Parameters.Add("@ExactId", SqlDbType.Int).Value = (object)exactId ?? DBNull.Value;
                command.Parameters.Add("@Offset", SqlDbType.BigInt).Value = (long)(pageNumber - 1) * pageSize;
                command.Parameters.Add("@PageSize", SqlDbType.Int).Value = pageSize;
                var customers = new DataTable();
                adapter.Fill(customers);
                return customers;
            }
        }

        internal static DataTable ReadChoices()
        {
            const string query = @"
SELECT CustomerID,
       CONCAT(FirstName, N' ', LastName,
              CASE
                  WHEN LicenseNumber IS NULL OR IssueDate IS NULL OR ExpiryDate IS NULL THEN N' [Missing license]'
                  WHEN ExpiryDate < CONVERT(DATE, SYSDATETIME()) THEN N' [Expired license]'
                  WHEN IssueDate > CONVERT(DATE, SYSDATETIME()) THEN N' [Not yet valid]'
                  ELSE N''
              END) AS DisplayName
FROM dbo.vw_CustomerDirectory
ORDER BY LastName, FirstName, CustomerID;";

            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                var choices = new DataTable();
                adapter.Fill(choices);
                return choices;
            }
        }

        internal static CustomerDetails Find(int customerId)
        {
            const string query = @"
SELECT FirstName, LastName, Email, PhoneNumbers, LicenseNumber, IssueDate, ExpiryDate
FROM dbo.vw_CustomerDirectory
WHERE CustomerID = @CustomerID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@CustomerID", SqlDbType.Int).Value = customerId;
                connection.Open();

                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new CustomerDetails
                    {
                        FirstName = reader.GetString(0),
                        LastName = reader.GetString(1),
                        Email = reader.GetString(2),
                        PhoneNumbers = reader.IsDBNull(3) ? null : reader.GetString(3),
                        LicenseNumber = reader.IsDBNull(4) ? null : reader.GetString(4),
                        LicenseIssueDate = reader.IsDBNull(5) ? (DateTime?)null : reader.GetDateTime(5),
                        LicenseExpiryDate = reader.IsDBNull(6) ? (DateTime?)null : reader.GetDateTime(6)
                    };
                }
            }
        }

        internal static int Save(string operation, int? customerId, CustomerDetails details)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_SaveCustomer", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Operation", SqlDbType.NVarChar, 6).Value = operation;
                var id = command.Parameters.Add("@CustomerID", SqlDbType.Int);
                id.Direction = ParameterDirection.InputOutput;
                id.Value = (object)customerId ?? DBNull.Value;

                if (details != null)
                {
                    command.Parameters.Add("@FirstName", SqlDbType.NVarChar, 60).Value = details.FirstName;
                    command.Parameters.Add("@LastName", SqlDbType.NVarChar, 60).Value = details.LastName;
                    command.Parameters.Add("@Email", SqlDbType.NVarChar, 254).Value = details.Email;
                    command.Parameters.Add("@PhoneNumbers", SqlDbType.NVarChar, 1000).Value = (object)details.PhoneNumbers ?? DBNull.Value;
                    command.Parameters.Add("@LicenseNumber", SqlDbType.NVarChar, 40).Value = (object)details.LicenseNumber ?? DBNull.Value;
                    command.Parameters.Add("@LicenseIssueDate", SqlDbType.Date).Value = (object)details.LicenseIssueDate ?? DBNull.Value;
                    command.Parameters.Add("@LicenseExpiryDate", SqlDbType.Date).Value = (object)details.LicenseExpiryDate ?? DBNull.Value;
                }

                connection.Open();
                command.ExecuteNonQuery();
                return (int)id.Value;
            }
        }
    }
}
