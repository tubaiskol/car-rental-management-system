using System;
using System.Data.SqlClient;
using System.Globalization;
using System.IO;
using System.Web.Hosting;
using System.Web.Security;
using System.Web.UI;
using Microsoft.AspNetCore.Identity;

namespace CarRental.Web
{
    public partial class Login : Page
    {
        private static readonly PasswordHasher<object> Hasher =
            new PasswordHasher<object>();

        protected void Page_Load(object sender, EventArgs e)
        {
            Response.Cache.SetNoStore();
            SignedOutMessage.Visible = !IsPostBack && !Request.IsAuthenticated &&
                Request.QueryString["signedOut"] == "1";
        }

        protected string VersionedUrl(string virtualPath)
        {
            string url = ResolveUrl(virtualPath);
            string physical = HostingEnvironment.MapPath(virtualPath);
            if (!string.IsNullOrEmpty(physical) && File.Exists(physical))
            {
                return url + "?v=" + File.GetLastWriteTimeUtc(physical).Ticks.ToString(CultureInfo.InvariantCulture);
            }

            return url;
        }

        protected void SignInButton_Click(object sender, EventArgs e)
        {
            var email = EmailInput.Text.Trim();
            var password = PasswordInput.Text;
            ErrorMessage.Text = string.Empty;

            if (email.Length == 0 || email.Length > 254 ||
                password.Length == 0 || password.Length > 1024)
            {
                ErrorMessage.Text = "Enter your work email and password.";
                return;
            }

            EmployeeLoginData account;
            try
            {
                account = EmployeeAccountRepository.FindByEmail(email);

                if (account == null ||
                    Hasher.VerifyHashedPassword(account, account.PasswordHash, password)
                        == PasswordVerificationResult.Failed)
                {
                    ErrorMessage.Text = "The email or password is incorrect.";
                    return;
                }
            }
            catch (SqlException)
            {
                ErrorMessage.Text = "Sign-in is temporarily unavailable. Please try again.";
                return;
            }
            catch (FormatException)
            {
                ErrorMessage.Text = "Sign-in is temporarily unavailable.";
                return;
            }

            var cookie = FormsAuthentication.GetAuthCookie(account.WorkEmail, false);
            var originalTicket = FormsAuthentication.Decrypt(cookie.Value);

            var ticketWithRoles = new FormsAuthenticationTicket(
                originalTicket.Version,
                originalTicket.Name,
                originalTicket.IssueDate,
                originalTicket.Expiration,
                originalTicket.IsPersistent,
                account.RoleCodes,
                originalTicket.CookiePath);

            cookie.Value = FormsAuthentication.Encrypt(ticketWithRoles);
            Response.Cookies.Add(cookie);
            Response.Redirect(ResolveUrl("~/Default.aspx"), false);
            Context.ApplicationInstance.CompleteRequest();
        }
    }
}