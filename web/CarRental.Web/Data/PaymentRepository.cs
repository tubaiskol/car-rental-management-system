using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal static class PaymentRepository
    {
        internal static DataTable ReadUnpaidInvoices(int page, int pageSize)
        {
            const string query = @"
SELECT b.RentalID, b.InvoiceNumber, b.RegistrationPlate, b.IssuedAt, b.FinalTotal,
       CONCAT(q.FirstName, N' ', q.LastName) AS CustomerName, COUNT_BIG(*) OVER () AS TotalCount
FROM dbo.vw_BillingWorkflowQueue AS b
JOIN dbo.vw_RentalWorkflowQueue AS q ON q.ReservationID = b.ReservationID
WHERE b.InvoiceNumber IS NOT NULL AND b.PaymentID IS NULL
ORDER BY b.IssuedAt DESC, b.InvoiceNumber DESC
OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            return RentalWorkflowRepository.ReadQueuePage(query, page, pageSize);
        }

        internal static int? Record(int reservationId, decimal amount, string method, decimal? cashReceived, string authorizationCode)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand("dbo.usp_RecordPayment", connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.Parameters.Add("@ReservationID", SqlDbType.Int).Value = reservationId;
                AddAmount(command, "@PaidAmount", amount);
                command.Parameters.Add("@PaymentMethod", SqlDbType.NVarChar, 12).Value = method;
                AddAmount(command, "@CashReceived", cashReceived);
                command.Parameters.Add("@SimulatedAuthorizationCode", SqlDbType.NVarChar, 60).Value = (object)authorizationCode ?? DBNull.Value;
                var id = command.Parameters.Add("@PaymentID", SqlDbType.Int);
                id.Direction = ParameterDirection.Output;
                var returnCode = command.Parameters.Add("@ReturnCode", SqlDbType.Int);
                returnCode.Direction = ParameterDirection.ReturnValue;

                connection.Open();
                command.ExecuteNonQuery();
                if (returnCode.Value is int code && code == 0 && id.Value is int paymentId && paymentId > 0)
                {
                    return paymentId;
                }

                return null;
            }
        }

        private static void AddAmount(SqlCommand command, string name, decimal? value)
        {
            var parameter = command.Parameters.Add(name, SqlDbType.Decimal);
            parameter.Precision = 23;
            parameter.Scale = 2;
            parameter.Value = (object)value ?? DBNull.Value;
        }
    }
}
