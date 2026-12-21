using System;
using System.Linq;
using System.Security.Principal;
using System.Threading;
using System.Web;
using System.Web.Optimization;
using System.Web.Routing;
using System.Web.Security;

namespace CarRental.Web
{
    public class Global : HttpApplication
    {
        public override void Init()
        {
            base.Init();
            PostAuthenticateRequest += SetEmployeePrincipal;
        }

        void Application_Start(object sender, EventArgs e)
        {
            // Code that runs on application startup
            RouteConfig.RegisterRoutes(RouteTable.Routes);
            BundleConfig.RegisterBundles(BundleTable.Bundles);
        }

        private void SetEmployeePrincipal(object sender, EventArgs e)
        {
            var identity = Context.User?.Identity as FormsIdentity;

            if (identity == null || !identity.IsAuthenticated)
            {
                return;
            }

            var roles = identity.Ticket.UserData.Split(',')
                .Select(role => role.Trim())
                .Where(role => role.Length > 0)
                .ToArray();

            var principal = new GenericPrincipal(identity, roles);
            Context.User = principal;
            Thread.CurrentPrincipal = principal;
        }
    }
}