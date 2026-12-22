using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class VehicleSearchCriteria
    {
        internal DateTime PickupAt { get; set; }
        internal DateTime ReturnAt { get; set; }
        internal int? CategoryId { get; set; }
        internal string SearchText { get; set; }
        internal decimal? MaxDailyRate { get; set; }
        internal string SortBy { get; set; }
    }

    internal static class VehicleSearchRepository
    {
        internal static DataTable Search(VehicleSearchCriteria criteria, int pageNumber, int pageSize)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_SearchAvailableVehicles", connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@PlannedPickupAt", SqlDbType.DateTime2).Value = criteria.PickupAt;
                command.Parameters.Add("@PlannedReturnAt", SqlDbType.DateTime2).Value = criteria.ReturnAt;
                command.Parameters.Add("@VehicleCategoryID", SqlDbType.Int).Value = (object)criteria.CategoryId ?? DBNull.Value;
                command.Parameters.Add("@SearchText", SqlDbType.NVarChar, 100).Value = (object)criteria.SearchText ?? DBNull.Value;
                var maxRate = command.Parameters.Add("@MaxDailyRate", SqlDbType.Decimal);
                maxRate.Precision = 12;
                maxRate.Scale = 2;
                maxRate.Value = (object)criteria.MaxDailyRate ?? DBNull.Value;
                command.Parameters.Add("@SortBy", SqlDbType.NVarChar, 15).Value = criteria.SortBy;
                command.Parameters.Add("@PageNumber", SqlDbType.Int).Value = pageNumber;
                command.Parameters.Add("@PageSize", SqlDbType.Int).Value = pageSize;

                var results = new DataTable();
                adapter.Fill(results);
                return results;
            }
        }
    }
}
