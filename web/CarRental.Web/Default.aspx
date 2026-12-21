<%@ Page Title="Car Rental Dashboard" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Default.aspx.cs" Inherits="CarRental.Web._Default" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <header class="workspace-page-heading">
            <h1>Car Rental Dashboard</h1>
            <p>Reports and daily tasks for your assigned roles.</p>
        </header>

        <asp:PlaceHolder ID="MissingRoleMessage" runat="server" Visible="false" EnableViewState="false">
            <p class="alert alert-warning" role="alert">No dashboard role is available for this sign-in. Sign out and sign in again. If the problem continues, contact your branch administrator.</p>
        </asp:PlaceHolder>

        <asp:Panel ID="AdminPanel" runat="server" Visible="false" EnableViewState="false" CssClass="role-dashboard">
            <h2>Branch Overview</h2>
            <asp:PlaceHolder ID="AdminReportError" runat="server" Visible="false">
                <p class="alert alert-warning" role="alert">The reports could not be loaded. Refresh the dashboard to try again.</p>
            </asp:PlaceHolder>

            <asp:PlaceHolder ID="AdminReports" runat="server" Visible="false">
                <div class="dashboard-grid">
                    <article class="workspace-card report-card" aria-labelledby="revenue-report">
                        <header class="report-heading">
                            <h3 id="revenue-report">Monthly Revenue</h3>
                            <p>Payments, category rankings and cumulative revenue</p>
                        </header>
                        <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="revenue-report" tabindex="0">
                            <asp:GridView ID="MonthlyRevenueGrid" runat="server" AutoGenerateColumns="false"
                                CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                EmptyDataText="No monthly revenue records are available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:BoundField DataField="RevenueMonth" HeaderText="Month" DataFormatString="{0:yyyy-MM}" />
                                    <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" />
                                    <asp:BoundField DataField="PaymentCount" HeaderText="Payments" />
                                    <asp:BoundField DataField="RevenueAmount" HeaderText="Revenue" DataFormatString="{0:N2}" />
                                    <asp:BoundField DataField="MonthlyRevenueRank" HeaderText="Monthly rank" />
                                    <asp:BoundField DataField="CumulativeRevenueAmount" HeaderText="Cumulative revenue" DataFormatString="{0:N2}" />
                                </Columns>
                            </asp:GridView>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="maintenance-report">
                        <header class="report-heading">
                            <h3 id="maintenance-report">Maintenance Expense</h3>
                            <p>Completed service visits and costs by month and category</p>
                        </header>
                        <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="maintenance-report" tabindex="0">
                            <asp:GridView ID="MaintenanceSummaryGrid" runat="server" AutoGenerateColumns="false"
                                CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                EmptyDataText="No maintenance expenses are available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:BoundField DataField="SummaryLabel" HeaderText="Summary level" />
                                    <asp:BoundField DataField="ExpenseMonth" HeaderText="Month" DataFormatString="{0:yyyy-MM}" NullDisplayText="All months" />
                                    <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" NullDisplayText="All categories" />
                                    <asp:BoundField DataField="CompletedMaintenanceCount" HeaderText="Completed visits" />
                                    <asp:BoundField DataField="TotalServiceCost" HeaderText="Total cost" DataFormatString="{0:N2}" />
                                </Columns>
                            </asp:GridView>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="hierarchy-report">
                        <header class="report-heading">
                            <h3 id="hierarchy-report">Employee Hierarchy</h3>
                            <p>Reporting lines from employees to supervisors</p>
                        </header>
                        <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="hierarchy-report" tabindex="0">
                            <asp:GridView ID="EmployeeHierarchyGrid" runat="server" AutoGenerateColumns="false"
                                CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                EmptyDataText="No employee hierarchy records are available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:BoundField DataField="EmployeeID" HeaderText="Employee ID" />
                                    <asp:BoundField DataField="EmployeeName" HeaderText="Employee" />
                                    <asp:BoundField DataField="SupervisorName" HeaderText="Supervisor" NullDisplayText="No supervisor" />
                                    <asp:BoundField DataField="HierarchyLevel" HeaderText="Level" />
                                    <asp:BoundField DataField="HierarchyPath" HeaderText="Hierarchy path" />
                                </Columns>
                            </asp:GridView>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="reservations-report">
                        <header class="report-heading">
                            <h3 id="reservations-report">Reservation Statuses</h3>
                            <p>Confirmed, converted and cancelled reservations by pickup month</p>
                        </header>
                        <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="reservations-report" tabindex="0">
                            <asp:GridView ID="ReservationStatusGrid" runat="server" AutoGenerateColumns="false"
                                CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                EmptyDataText="No monthly reservation records are available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:BoundField DataField="PickupMonth" HeaderText="Pickup month" DataFormatString="{0:yyyy-MM}" />
                                    <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" />
                                    <asp:BoundField DataField="ConfirmedCount" HeaderText="Confirmed" />
                                    <asp:BoundField DataField="ConvertedCount" HeaderText="Converted to rental" />
                                    <asp:BoundField DataField="CancelledCount" HeaderText="Cancelled" />
                                    <asp:BoundField DataField="TotalReservations" HeaderText="Total reservations" />
                                </Columns>
                            </asp:GridView>
                        </div>
                    </article>
                </div>
            </asp:PlaceHolder>
        </asp:Panel>

        <asp:Panel ID="RentalPanel" runat="server" Visible="false" EnableViewState="false" CssClass="role-dashboard">
            <h2>Rental Desk</h2>
            <div class="dashboard-grid">
                <article class="workspace-card operation-card">
                    <h3>Vehicle Availability</h3>
                    <p>Check which vehicles can be booked for a customer’s rental dates.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/VehicleSearch">Search vehicles <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Customer Records</h3>
                    <p>Register customers and keep contact and driving licence details current.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/Customers">Manage customers <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Reservations</h3>
                    <p>Confirm the vehicle, rental period and optional services for a customer.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/CreateReservation">Create reservation <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Pickups and Returns</h3>
                    <p>Open rentals at pickup and record the vehicle condition at handover or return.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/VehiclePickup">Vehicle pickup <span aria-hidden="true">→</span></a>
                        <a runat="server" href="~/VehicleReturn">Vehicle return <span aria-hidden="true">→</span></a>
                    </div>
                </article>
            </div>
        </asp:Panel>

        <asp:Panel ID="FleetPanel" runat="server" Visible="false" EnableViewState="false" CssClass="role-dashboard">
            <h2>Fleet Operations</h2>
            <div class="dashboard-grid">
                <article class="workspace-card operation-card">
                    <h3>Vehicle Register</h3>
                    <p>Review vehicle specifications, categories and current operating status.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/FleetVehicles">View fleet vehicles <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>New Fleet Entries</h3>
                    <p>Record the registration plate, make, model and category for a vehicle joining the fleet.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/FleetVehicles?mode=new">Register vehicle <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Vehicle Updates</h3>
                    <p>Open a vehicle record to update its details or operational status.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/FleetVehicles">Find a vehicle to edit <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Fleet Retirements</h3>
                    <p>Open the vehicle record and choose Retire vehicle when it leaves service.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/FleetVehicles">Find a vehicle to retire <span aria-hidden="true">→</span></a>
                    </div>
                </article>
            </div>
        </asp:Panel>

        <asp:Panel ID="BillingPanel" runat="server" Visible="false" EnableViewState="false" CssClass="role-dashboard">
            <h2>Billing</h2>
            <div class="dashboard-grid">
                <article class="workspace-card operation-card">
                    <h3>Completed Rentals</h3>
                    <p>Create an itemized invoice for a rental that has been returned.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/IssueInvoice">Issue invoice <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Outstanding Invoices</h3>
                    <p>Review the amount due and select an open invoice to settle.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/RecordPayment">Open payment queue <span aria-hidden="true">→</span></a>
                    </div>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Cash Payments</h3>
                    <p>Select Cash and enter the amount received to record the payment.</p>
                </article>
                <article class="workspace-card operation-card">
                    <h3>Simulated Card Payments</h3>
                    <p>Select Card to record a simulated card payment.</p>
                </article>
            </div>
        </asp:Panel>
    </main>
</asp:Content>