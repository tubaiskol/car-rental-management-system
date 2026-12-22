using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using System.Web.Hosting;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class SiteMaster : MasterPage
    {
        private int _workflowStep;

        protected string RoleLabel { get; private set; }
        protected string AvatarUrl { get; private set; }
        protected string EmployeeDisplayName { get; private set; }
        protected string BreadcrumbLabel => Page is _Default ? "Dashboard" : Page.Title;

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

        protected override void OnPreRender(EventArgs e)
        {
            if (Request.IsAuthenticated)
            {
                AccountArea.Visible = true;
                NavigationArea.Visible = true;

                var roles = new List<string>();
                ShowRole(AdminNavigation, roles, "BRANCH_ADMINISTRATOR", "Branch Administrator", "branch_administrator_photo.jpeg");
                ShowRole(RentalNavigation, roles, "RENTAL_AGENT", "Rental Agent", "rental_agent_photo.jpeg");
                ShowRole(FleetNavigation, roles, "FLEET_STAFF", "Fleet Staff", "fleet_staff_photo.jpeg");
                ShowRole(BillingNavigation, roles, "BILLING_STAFF", "Billing Staff", "billing_staff_photo.jpeg");
                RoleLabel = roles.Count > 0 ? string.Join(" · ", roles) : "Employee";
                EmployeeDisplayName = DisplayNameFromEmail(Context.User.Identity.Name);
                _workflowStep = GetWorkflowStep();
                WorkflowProgress.Visible = _workflowStep > 0;
            }

            base.OnPreRender(e);
        }

        private int GetWorkflowStep()
        {
            if (RentalNavigation.Visible)
            {
                if (Page is CreateReservation) return 1;
                if (Page is VehiclePickup) return 2;
                if (Page is VehicleReturn) return 3;
            }

            if (BillingNavigation.Visible)
            {
                if (Page is IssueInvoice) return 4;
                if (Page is RecordPayment) return 5;
            }

            return 0;
        }

        protected string CurrentWorkflowStep(int step)
        {
            return _workflowStep == step ? "step" : "false";
        }

        protected string WorkflowStepState(int step)
        {
            if (_workflowStep == step) return "current";
            return step < _workflowStep ? "done" : "upcoming";
        }

        protected void WorkspaceSignOut_LoggingOut(object sender, LoginCancelEventArgs e)
        {
            Session.Clear();
            Session.Abandon();
        }

        private static string DisplayNameFromEmail(string email)
        {
            int domainStart = email.IndexOf('@');
            if (domainStart <= 0)
            {
                return null;
            }

            string localPart = email.Substring(0, domainStart);
            return Regex.IsMatch(localPart, @"^\p{L}+(?:\.\p{L}+)+$")
                ? CultureInfo.InvariantCulture.TextInfo.ToTitleCase(localPart.Replace('.', ' ').ToLowerInvariant())
                : null;
        }

        private void ShowRole(PlaceHolder navigation, List<string> roles, string roleCode, string label, string avatarFile)
        {
            navigation.Visible = Context.User.IsInRole(roleCode);
            if (navigation.Visible)
            {
                roles.Add(label);
                if (AvatarUrl == null)
                {
                    AvatarUrl = ResolveUrl("~/Content/Images/" + avatarFile);
                }
            }
        }
    }
}
