using System;
using System.Configuration;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal static class DBConnection
    {
        internal static SqlConnection CreateConnection()
        {
            var settings = ConfigurationManager.ConnectionStrings["CarRentalDb"];

            if (settings == null || string.IsNullOrWhiteSpace(settings.ConnectionString))
            {
                throw new InvalidOperationException(
                    "CarRentalDb connection settings did not found in Web.config file.");
            }

            return new SqlConnection(settings.ConnectionString);
        }
    }
}