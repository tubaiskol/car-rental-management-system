<%@ Page Title="About" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="About.aspx.cs" Inherits="CarRental.Web.About" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <header class="workspace-page-heading">
            <h1>About CarDone</h1>
            <p>CarDone brings rental desk, fleet, administration and billing work into one employee workspace.</p>
        </header>
        <section class="role-dashboard" aria-labelledby="workspace-roles">
            <h2 id="workspace-roles">Workspace Roles</h2>
            <div class="dashboard-grid">
                <article class="workspace-card operation-card">
                    <h3>Branch Administrator</h3>
                    <p>Manage vehicle categories and pricing plans, review branch reports, and inspect the audit log.</p>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Rental Agent</h3>
                    <p>Register customers, check vehicle availability, create reservations, and handle pickups and returns.</p>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Fleet Staff</h3>
                    <p>Register vehicles, update their records and operational status, and retire vehicles from service.</p>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Billing Staff</h3>
                    <p>Issue itemized invoices for completed rentals and record cash or simulated card payments.</p>
                </article>
            </div>
        </section>
    </main>
</asp:Content>
