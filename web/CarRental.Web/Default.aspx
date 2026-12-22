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
                <script id="dashboard-chart-data" type="application/json"><%= DashboardChartJson %></script>
                <div class="dashboard-grid">
                    <article class="workspace-card report-card" aria-labelledby="revenue-report" data-report-card="revenue">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="revenue-report">Monthly Revenue</h3>
                                <p>Payments, category rankings and cumulative revenue</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-kpi="revenue"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Monthly revenue view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="revenue-report" tabindex="0">
                                <asp:GridView ID="MonthlyRevenueGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No monthly revenue records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="RevenueMonth" HeaderText="Month" DataFormatString="{0:MMM yyyy}" />
                                        <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" />
                                        <asp:BoundField DataField="PaymentCount" HeaderText="Payments" />
                                        <asp:BoundField DataField="RevenueAmount" HeaderText="Revenue" DataFormatString="{0:N2}" />
                                        <asp:BoundField DataField="MonthlyRevenueRank" HeaderText="Monthly rank" />
                                        <asp:BoundField DataField="CumulativeRevenueAmount" HeaderText="Cumulative revenue" DataFormatString="{0:N2}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="maintenance-report" data-report-card="maintenance">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="maintenance-report">Maintenance Expense</h3>
                                <p>Completed service visits and costs by month and category</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-kpi="maintenance"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Maintenance expense view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="maintenance-report" tabindex="0">
                                <asp:GridView ID="MaintenanceSummaryGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No maintenance expenses are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="SummaryLabel" HeaderText="Summary level" />
                                        <asp:BoundField DataField="ExpenseMonth" HeaderText="Month" DataFormatString="{0:MMM yyyy}" NullDisplayText="All months" />
                                        <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" NullDisplayText="All categories" />
                                        <asp:BoundField DataField="CompletedMaintenanceCount" HeaderText="Completed visits" />
                                        <asp:BoundField DataField="TotalServiceCost" HeaderText="Total cost" DataFormatString="{0:N2}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="hierarchy-report" data-report-card="hierarchy">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="hierarchy-report">Employee Hierarchy</h3>
                                <p>Reporting lines from employees to supervisors</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-kpi="hierarchy"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Employee hierarchy view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Tree</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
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
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="reservations-report" data-report-card="reservations">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="reservations-report">Reservation Statuses</h3>
                                <p>Confirmed, converted and cancelled reservations by pickup month</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-kpi="reservations"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Reservation statuses view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="reservations-report" tabindex="0">
                                <asp:GridView ID="ReservationStatusGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No monthly reservation records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="PickupMonth" HeaderText="Pickup month" DataFormatString="{0:MMM yyyy}" />
                                        <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" />
                                        <asp:BoundField DataField="ConfirmedCount" HeaderText="Confirmed" />
                                        <asp:BoundField DataField="ConvertedCount" HeaderText="Converted to rental" />
                                        <asp:BoundField DataField="CancelledCount" HeaderText="Cancelled" />
                                        <asp:BoundField DataField="TotalReservations" HeaderText="Total reservations" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card report-card-wide" aria-labelledby="top-vehicles-report">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="top-vehicles-report">Top Revenue Vehicles</h3>
                                <p>Highest invoiced revenue per vehicle across the fleet</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi"><span class="report-kpi-value"><asp:Literal ID="TopVehicleRevenueKpi" runat="server" Mode="Encode" /></span><span class="report-kpi-sub">Top 10 invoiced total</span></div>
                            </div>
                        </header>
                        <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="top-vehicles-report" tabindex="0">
                            <asp:GridView ID="TopVehicleRevenueGrid" runat="server" AutoGenerateColumns="false"
                                CssClass="table table-sm table-striped align-middle mb-0" GridLines="None"
                                EmptyDataText="No invoiced vehicle revenue records are available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" ItemStyle-CssClass="fleet-plate-col fw-semibold" />
                                    <asp:BoundField DataField="CategoryName" HeaderText="Category" />
                                    <asp:BoundField DataField="InvoiceCount" HeaderText="Invoices" DataFormatString="{0:N0}" />
                                    <asp:TemplateField HeaderText="Total invoiced">
                                        <ItemTemplate><strong>&#8378;<%#: Eval("TotalInvoicedAmount", "{0:N2}") %></strong></ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                    </article>
                </div>
            </asp:PlaceHolder>
        </asp:Panel>

        <asp:Panel ID="RentalPanel" runat="server" Visible="false" EnableViewState="false" CssClass="role-dashboard">
            <h2>Rental Desk</h2>
            <asp:PlaceHolder ID="RentalReportError" runat="server" Visible="false">
                <p class="alert alert-warning" role="alert">Rental desk analytics could not be loaded. Refresh the dashboard to try again.</p>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="RentalReports" runat="server" Visible="false">
                <script id="rental-chart-data" type="application/json"><%= RentalChartJson %></script>
                <div class="rental-kpi-strip mb-3">
                    <a class="workspace-card rental-kpi-card" runat="server" href="~/VehiclePickup">
                        <span class="rental-kpi-label">Pending Pickups</span>
                        <strong class="rental-kpi-value"><asp:Literal ID="RentalPendingPickupsKpi" runat="server" Mode="Encode" /></strong>
                        <span class="rental-kpi-sub">Confirmed reservations waiting &rarr;</span>
                    </a>
                    <a class="workspace-card rental-kpi-card rental-kpi-danger" runat="server" href="~/VehiclePickup?bucket=overdue">
                        <span class="rental-kpi-label">Overdue Pickups</span>
                        <strong class="rental-kpi-value"><asp:Literal ID="RentalOverduePickupsKpi" runat="server" Mode="Encode" /></strong>
                        <span class="rental-kpi-sub">Past planned pickup time &rarr;</span>
                    </a>
                    <a class="workspace-card rental-kpi-card rental-kpi-warn" runat="server" href="~/VehicleReturn">
                        <span class="rental-kpi-label">Open Rentals</span>
                        <strong class="rental-kpi-value"><asp:Literal ID="RentalOpenRentalsKpi" runat="server" Mode="Encode" /></strong>
                        <span class="rental-kpi-sub">Vehicles currently out &rarr;</span>
                    </a>
                    <a class="workspace-card rental-kpi-card rental-kpi-ok" runat="server" href="~/Customers">
                        <span class="rental-kpi-label">Valid Licenses</span>
                        <strong class="rental-kpi-value"><asp:Literal ID="RentalValidLicensesKpi" runat="server" Mode="Encode" /></strong>
                        <span class="rental-kpi-sub"><asp:Literal ID="RentalValidLicensesSub" runat="server" Mode="Encode" /></span>
                    </a>
                </div>
                <div class="dashboard-grid mb-3">
                    <article class="workspace-card report-card" aria-labelledby="rental-pipeline-report" data-rental-card="rental-pipeline">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="rental-pipeline-report">Rental Desk Pipeline</h3>
                                <p>Reservations and rentals by operational stage</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-rental-kpi="rental-pipeline"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Rental pipeline view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="rental-pipeline-report" tabindex="0">
                                <asp:GridView ID="RentalPipelineGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No reservation records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="StageLabel" HeaderText="Stage" />
                                        <asp:BoundField DataField="RecordCount" HeaderText="Count" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="EstimatedValue" HeaderText="Estimated total" DataFormatString="{0:N2}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="rental-category-report" data-rental-card="rental-categories">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="rental-category-report">Demand by Category</h3>
                                <p>Confirmed and converted bookings across vehicle classes</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-rental-kpi="rental-categories"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Category demand view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="rental-category-report" tabindex="0">
                                <asp:GridView ID="RentalCategoryGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No category booking records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" />
                                        <asp:BoundField DataField="ConfirmedCount" HeaderText="Confirmed" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="ConvertedCount" HeaderText="Converted" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="TotalBookings" HeaderText="Total" DataFormatString="{0:N0}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="rental-monthly-report" data-rental-card="rental-monthly">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="rental-monthly-report">Monthly Booking Activity</h3>
                                <p>Planned pickups and completed returns by month</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-rental-kpi="rental-monthly"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Monthly booking activity view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="rental-monthly-report" tabindex="0">
                                <asp:GridView ID="RentalMonthlyGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No monthly booking records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="ActivityMonth" HeaderText="Month" DataFormatString="{0:MMM yyyy}" />
                                        <asp:BoundField DataField="TotalCount" HeaderText="Total" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="AwaitingPickupCount" HeaderText="Awaiting pickup" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="OpenRentalCount" HeaderText="Open" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="ReturnedCount" HeaderText="Returned" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="CancelledCount" HeaderText="Cancelled" DataFormatString="{0:N0}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="rental-license-report" data-rental-card="rental-licenses">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="rental-license-report">Customer License Readiness</h3>
                                <p>Driver&rsquo;s license validity across registered customers</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-rental-kpi="rental-licenses"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="License readiness view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="rental-license-report" tabindex="0">
                                <asp:GridView ID="RentalLicenseGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No customer license records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="LicenseStatus" HeaderText="License status" />
                                        <asp:BoundField DataField="CustomerCount" HeaderText="Customers" DataFormatString="{0:N0}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                </div>
            </asp:PlaceHolder>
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
            <asp:PlaceHolder ID="FleetReportError" runat="server" Visible="false">
                <p class="alert alert-warning" role="alert">Fleet analytics could not be loaded. Refresh the dashboard to try again.</p>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="FleetReports" runat="server" Visible="false">
                <script id="fleet-chart-data" type="application/json"><%= FleetChartJson %></script>
                <div class="dashboard-grid mb-3">
                    <article class="workspace-card report-card" aria-labelledby="fleet-status-report" data-fleet-card="fleet-status">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="fleet-status-report">Fleet Status</h3>
                                <p>Active, out of service and retired vehicles</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-fleet-kpi="fleet-status"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Fleet status view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="fleet-status-report" tabindex="0">
                                <asp:GridView ID="FleetStatusGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No fleet vehicles are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="StatusLabel" HeaderText="Operational status" />
                                        <asp:BoundField DataField="VehicleCount" HeaderText="Vehicles" DataFormatString="{0:N0}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="fleet-maintenance-report" data-fleet-card="fleet-maintenance">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="fleet-maintenance-report">Monthly Maintenance &amp; Repairs</h3>
                                <p>Completed service visits and repair costs by month</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-fleet-kpi="fleet-maintenance"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Fleet maintenance view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="fleet-maintenance-report" tabindex="0">
                                <asp:GridView ID="FleetMaintenanceGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No maintenance records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="SummaryLabel" HeaderText="Summary level" />
                                        <asp:BoundField DataField="ExpenseMonth" HeaderText="Month" DataFormatString="{0:MMM yyyy}" NullDisplayText="All months" />
                                        <asp:BoundField DataField="CategoryName" HeaderText="Vehicle category" NullDisplayText="All categories" />
                                        <asp:BoundField DataField="CompletedMaintenanceCount" HeaderText="Completed visits" />
                                        <asp:BoundField DataField="TotalServiceCost" HeaderText="Total cost" DataFormatString="{0:N2}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card report-card-wide" aria-labelledby="fleet-history-report">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="fleet-history-report">Recent Vehicle Rental History &amp; Turnaround</h3>
                                <p>Completed rentals, distance driven and idle turnaround time between trips</p>
                            </div>
                        </header>
                        <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="fleet-history-report" tabindex="0">
                            <asp:GridView ID="FleetRentalHistoryGrid" runat="server" AutoGenerateColumns="false"
                                CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                EmptyDataText="No completed vehicle rental history is available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" ItemStyle-CssClass="fleet-plate-col fw-semibold" />
                                    <asp:BoundField DataField="CategoryName" HeaderText="Category" />
                                    <asp:TemplateField HeaderText="Pickup">
                                        <ItemTemplate><%#: FormatDateTime(Eval("ActualPickupAt")) %></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Return">
                                        <ItemTemplate><%#: FormatDateTime(Eval("ActualReturnAt")) %></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Distance">
                                        <ItemTemplate><%#: Eval("DistanceDrivenKm", "{0:N0}") %> km</ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Idle turnaround">
                                        <ItemTemplate><%#: FormatIdleDuration(Eval("IdleMinutes")) %></ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                    </article>
                </div>
            </asp:PlaceHolder>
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
                    <h3>Vehicle Maintenance</h3>
                    <p>Schedule service visits, update open appointments and record completed repair costs.</p>
                    <div class="operation-links">
                        <a runat="server" href="~/VehicleMaintenance">Manage maintenance <span aria-hidden="true">→</span></a>
                        <a runat="server" href="~/VehicleMaintenance?mode=new#maintenance-editor">Schedule visit <span aria-hidden="true">→</span></a>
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
            <asp:PlaceHolder ID="BillingReportError" runat="server" Visible="false">
                <p class="alert alert-warning" role="alert">Billing analytics could not be loaded. Refresh the dashboard to try again.</p>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="BillingReports" runat="server" Visible="false">
                <script id="billing-chart-data" type="application/json"><%= BillingChartJson %></script>
                <div class="dashboard-grid mb-3">
                    <article class="workspace-card report-card" aria-labelledby="billing-status-report" data-billing-card="billing-status">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="billing-status-report">Settlement Status</h3>
                                <p>Paid, unpaid and awaiting-invoice completed rentals</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-billing-kpi="billing-status"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Settlement status view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="billing-status-report" tabindex="0">
                                <asp:GridView ID="BillingStatusGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No billing records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="StatusLabel" HeaderText="Status" />
                                        <asp:BoundField DataField="RentalCount" HeaderText="Count" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="InvoicedAmount" HeaderText="Invoiced" DataFormatString="{0:N2}" />
                                        <asp:BoundField DataField="CollectedAmount" HeaderText="Collected" DataFormatString="{0:N2}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card" aria-labelledby="billing-monthly-report" data-billing-card="billing-monthly">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="billing-monthly-report">Monthly Collections</h3>
                                <p>Collected payments and invoiced totals by month</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi" data-billing-kpi="billing-monthly"></div>
                                <div class="report-view-toggle" role="tablist" aria-label="Monthly collections view" hidden>
                                    <button type="button" role="tab" aria-selected="true" data-report-tab="visual">Chart</button>
                                    <button type="button" role="tab" aria-selected="false" data-report-tab="table">Table</button>
                                </div>
                            </div>
                        </header>
                        <div class="report-visual-panel" data-report-panel="visual" hidden></div>
                        <div class="report-table-panel" data-report-panel="table">
                            <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="billing-monthly-report" tabindex="0">
                                <asp:GridView ID="BillingMonthlyGrid" runat="server" AutoGenerateColumns="false"
                                    CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                    EmptyDataText="No monthly invoice records are available.">
                                    <HeaderStyle CssClass="table-light" />
                                    <Columns>
                                        <asp:BoundField DataField="BillingMonth" HeaderText="Month" DataFormatString="{0:MMM yyyy}" />
                                        <asp:BoundField DataField="InvoiceCount" HeaderText="Invoices" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="PaidCount" HeaderText="Paid" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="UnpaidCount" HeaderText="Unpaid" DataFormatString="{0:N0}" />
                                        <asp:BoundField DataField="InvoicedTotal" HeaderText="Invoiced" DataFormatString="{0:N2}" />
                                        <asp:BoundField DataField="CollectedTotal" HeaderText="Collected" DataFormatString="{0:N2}" />
                                    </Columns>
                                </asp:GridView>
                            </div>
                        </div>
                    </article>
                    <article class="workspace-card report-card report-card-wide" aria-labelledby="billing-full-units-report">
                        <header class="report-heading report-heading-visual">
                            <div class="report-heading-copy">
                                <h3 id="billing-full-units-report">Full-Breakdown Invoices</h3>
                                <p>Invoices combining daily rental, optional services and fixed refueling charges</p>
                            </div>
                            <div class="report-heading-meta">
                                <div class="report-kpi"><span class="report-kpi-value"><asp:Literal ID="BillingFullUnitCount" runat="server" Mode="Encode" /></span><span class="report-kpi-sub">All 3 billing units</span></div>
                            </div>
                        </header>
                        <div class="table-responsive admin-report-table mt-2" role="region" aria-labelledby="billing-full-units-report" tabindex="0">
                            <asp:GridView ID="BillingFullUnitGrid" runat="server" AutoGenerateColumns="false"
                                CssClass="paged-table table table-sm table-striped align-middle mb-0" GridLines="None"
                                EmptyDataText="No invoices contain all three billing units yet.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:TemplateField HeaderText="Invoice">
                                        <ItemTemplate><strong>#<%#: Eval("InvoiceNumber") %></strong></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" ItemStyle-CssClass="fleet-plate-col" />
                                    <asp:TemplateField HeaderText="Issued at">
                                        <ItemTemplate><%#: FormatDateTime(Eval("IssuedAt")) %></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Final total">
                                        <ItemTemplate><strong>&#8378;<%#: Eval("FinalTotal", "{0:N2}") %></strong></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Status">
                                        <ItemTemplate><span class="admin-pill <%# string.Equals(Convert.ToString(Eval("PaymentStatus")), "Paid", StringComparison.OrdinalIgnoreCase) ? "license-valid" : "billing-unpaid-pill" %>"><%#: Eval("PaymentStatus") %></span></ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                    </article>
                </div>
            </asp:PlaceHolder>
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