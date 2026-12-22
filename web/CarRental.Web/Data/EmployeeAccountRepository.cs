using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class EmployeeLoginData
    {
        public int EmployeeId { get; set; }
        public string WorkEmail { get; set; }
        public string PasswordHash { get; set; }
        public string RoleCodes { get; set; }
    }

    internal static class EmployeeAccountRepository
    {
        internal static EmployeeLoginData FindByEmail(string workEmail)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_GetEmployeeLogin", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@WorkEmail", SqlDbType.NVarChar, 254).Value = workEmail;

                connection.Open();

                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new EmployeeLoginData
                    {
                        EmployeeId = reader.GetInt32(reader.GetOrdinal("EmployeeID")),
                        WorkEmail = reader.GetString(reader.GetOrdinal("WorkEmail")),
                        PasswordHash = reader.GetString(reader.GetOrdinal("PasswordHash")),
                        RoleCodes = reader.GetString(reader.GetOrdinal("RoleCodes"))
                    };
                }
            }
        }
    }
}