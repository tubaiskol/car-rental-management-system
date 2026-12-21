<%@ Page Title="Workspace Help" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Contact.aspx.cs" Inherits="CarRental.Web.Contact" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <header class="workspace-page-heading">
            <h1>Workspace Help</h1>
            <p>Get help with employee access, role assignments and transaction errors.</p>
        </header>

        <div class="help-grid">
            <article class="workspace-card help-card">
                <h2>Account Access</h2>
                <p>Sign in with your work email. If you’re locked out or need to regain access, contact your branch administrator.</p>
            </article>
            <article class="workspace-card help-card">
                <h2>Role Changes</h2>
                <p>Ask your branch administrator to review your assigned roles if you’re missing a tool you need for your work.</p>
            </article>
            <article class="workspace-card help-card">
                <h2>Transaction Errors</h2>
                <p>If you see a rollback or a failed operation, note the message shown and record what you were doing when it appeared.</p>
                <a href="#error-report">See the error report checklist <span aria-hidden="true">↓</span></a>
            </article>
        </div>

        <section class="workspace-card help-checklist" aria-labelledby="error-report">
            <h2 id="error-report" tabindex="-1">What to Include in an Error Report</h2>
            <ul>
                <li><strong>Page and action</strong><span>Which screen you were on and what you tried to do.</span></li>
                <li><strong>Time of the incident</strong><span>The date, time and time zone, if known.</span></li>
                <li><strong>Role and branch</strong><span>The role you were working in and your branch.</span></li>
                <li><strong>Affected record</strong><span>The reservation number, vehicle plate or invoice number.</span></li>
                <li><strong>Error message</strong><span>The exact message, with a screenshot if useful. Remove passwords and payment details.</span></li>
            </ul>
        </section>
    </main>
</asp:Content>
