using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal sealed class PricingPlanDetails
    {
        internal int CategoryId { get; set; }
        internal string CategoryName { get; set; }
        internal decimal DailyRate { get; set; }
        internal DateTime StartDate { get; set; }
        internal DateTime? EndDate { get; set; }
        internal bool ClosePreviousOpenPlan { get; set; }
    }

    internal static class PricingPlanRepository
    {
        internal static DataTable ReadAll()
        {
            const string query = @"
SELECT PricingPlanID, CategoryName, DailyRate, RateStartDate, RateEndDate
FROM dbo.vw_PricingPlanDirectory
ORDER BY CategoryName, RateStartDate DESC, PricingPlanID DESC;";

            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(query, connection))
            {
                var plans = new DataTable();
                adapter.Fill(plans);
                return plans;
            }
        }

        internal static PricingPlanDetails Find(int planId)
        {
            const string query = @"
SELECT VehicleCategoryID, CategoryName, DailyRate, RateStartDate, RateEndDate
FROM dbo.vw_PricingPlanDirectory
WHERE PricingPlanID = @PricingPlanID;";

            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(query, connection))
            {
                command.Parameters.Add("@PricingPlanID", SqlDbType.Int).Value = planId;
                connection.Open();

                using (var reader = command.ExecuteReader(CommandBehavior.SingleRow))
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new PricingPlanDetails
                    {
                        CategoryId = reader.GetInt32(0),
                        CategoryName = reader.GetString(1),
                        DailyRate = reader.GetDecimal(2),
                        StartDate = reader.GetDateTime(3),
                        EndDate = reader.IsDBNull(4) ? (DateTime?)null : reader.GetDateTime(4)
                    };
                }
            }
        }

        internal static int Save(string operation, int? planId, PricingPlanDetails details)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_SavePricingPlan", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@Operation", SqlDbType.NVarChar, 10).Value = operation;
                var id = command.Parameters.Add("@PricingPlanID", SqlDbType.Int);
                id.Direction = ParameterDirection.InputOutput;
                id.Value = (object)planId ?? DBNull.Value;

                if (details != null)
                {
                    command.Parameters.Add("@VehicleCategoryID", SqlDbType.Int).Value = details.CategoryId;
                    var rate = command.Parameters.Add("@DailyRate", SqlDbType.Decimal);
                    rate.Precision = 12;
                    rate.Scale = 2;
                    rate.Value = details.DailyRate;
                    command.Parameters.Add("@RateStartDate", SqlDbType.Date).Value = details.StartDate;
                    command.Parameters.Add("@RateEndDate", SqlDbType.Date).Value = (object)details.EndDate ?? DBNull.Value;
                    command.Parameters.Add("@ClosePreviousOpenPlan", SqlDbType.Bit).Value = details.ClosePreviousOpenPlan;
                }

                connection.Open();
                command.ExecuteNonQuery();
                return (int)id.Value;
            }
        }
    }
}
