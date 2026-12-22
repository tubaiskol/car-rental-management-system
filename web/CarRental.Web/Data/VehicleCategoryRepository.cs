using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal static class VehicleCategoryRepository
    {
        internal static DataTable ReadAll()
        {
            const string query = @"
SELECT VehicleCategoryID, CategoryName
FROM dbo.vw_VehicleCategoryDirectory
ORDER BY CategoryName, VehicleCategoryID;";

            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                var categories = new DataTable();
                adapter.Fill(categories);
                return categories;
            }
        }

        internal static string FindName(int categoryId)
        {
            const string query = @"
SELECT CategoryName
FROM dbo.vw_VehicleCategoryDirectory
WHERE VehicleCategoryID = @VehicleCategoryID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@VehicleCategoryID", SqlDbType.Int).Value = categoryId;
                connection.Open();
                return (string)command.ExecuteScalar();
            }
        }

        internal static int Save(string operation, int? categoryId, string name)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_SaveVehicleCategory", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Operation", SqlDbType.NVarChar, 10).Value = operation;
                var id = command.Parameters.Add("@VehicleCategoryID", SqlDbType.Int);
                id.Direction = ParameterDirection.InputOutput;
                id.Value = (object)categoryId ?? DBNull.Value;
                command.Parameters.Add("@CategoryName", SqlDbType.NVarChar, 60).Value = (object)name ?? DBNull.Value;

                connection.Open();
                command.ExecuteNonQuery();
                return (int)id.Value;
            }
        }
    }
}
