<%@ Page Title="Vehicle Pickup" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="VehiclePickup.aspx.cs" Inherits="CarRental.Web.VehiclePickup" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Vehicle pickup is available to rental agents.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="PickupContent" runat="server" Visible="false">
            <header class="workspace-page-heading">
                <h1>Vehicle Pickup</h1>
                <p>Select a confirmed reservation to record the handover and start the rental.</p>
            </header>
            <asp:PlaceHolder ID="SuccessPanel" runat="server" Visible="false">
                <section class="alert rental-success workflow-feedback" role="status" tabindex="-1">
                    <h2 class="h5"><asp:Literal ID="SuccessHeading" runat="server" Mode="Encode" Text="Pickup completed" /></h2>
                    <p class="mb-0"><asp:Literal ID="SuccessMessage" runat="server" Mode="Encode" /></p>
                </section>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="RollbackPanel" runat="server" Visible="false">
                <section class="alert admin-alert workflow-feedback" role="alert" tabindex="-1">
                    <h2 class="h5"><asp:Literal ID="RollbackHeading" runat="server" Mode="Encode" Text="Pickup rolled back" /></h2>
                    <p><asp:Literal ID="RollbackReason" runat="server" Mode="Encode" /></p>
                    <p class="mb-0"><asp:Literal ID="RollbackDetail" runat="server" Mode="Encode" Text="No rental or pickup inspection was saved for this attempt." /></p>
                </section>
            </asp:PlaceHolder>
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <asp:PlaceHolder ID="QueuePanel" runat="server" Visible="false">
                <section class="workspace-card admin-list-card rental-queue" aria-labelledby="pickup-queue" data-server-search="true">
                    <header class="admin-card-heading pickup-queue-header">
                        <div class="pickup-queue-top">
                            <h2 id="pickup-queue">Approved Reservations Queue</h2>
                            <div class="pickup-queue-tools">
                                <asp:Panel runat="server" CssClass="directory-search-form" DefaultButton="QueueSearchButton">
                                    <asp:TextBox ID="QueueSearchInput" runat="server" TextMode="Search" MaxLength="100" CssClass="form-control directory-search-input"
                                        placeholder="Search all reservations (name, plate, ID)..." aria-label="Search all approved reservations" />
                                    <asp:Button ID="QueueSearchButton" runat="server" Text="Search" CssClass="btn btn-outline-secondary"
                                        OnClick="QueueSearchButton_Click" formnovalidate="formnovalidate" />
                                    <asp:HyperLink ID="ClearQueueSearchLink" runat="server" Visible="false" CssClass="btn btn-outline-secondary">Clear</asp:HyperLink>
                                </asp:Panel>
                            </div>
                        </div>
                        <div class="pickup-queue-bar">
                            <nav class="pickup-bucket-tabs" aria-label="Pickup schedule filter">
                                <asp:HyperLink ID="AllBucketLink" runat="server" CssClass="pickup-bucket-tab" />
                                <asp:HyperLink ID="OverdueBucketLink" runat="server" CssClass="pickup-bucket-tab pickup-bucket-overdue" />
                                <asp:HyperLink ID="TodayBucketLink" runat="server" CssClass="pickup-bucket-tab" />
                                <asp:HyperLink ID="UpcomingBucketLink" runat="server" CssClass="pickup-bucket-tab" />
                            </nav>
                            <div class="pickup-batch-actions" data-batch-cancel-bar="true">
                                <button type="button" class="btn btn-sm btn-outline-danger pickup-batch-btn" data-open-dialog="batch-cancel-dialog" data-batch-trigger="true" disabled>
                                    Cancel selected (<span data-batch-count="true">0</span>)
                                </button>
                            </div>
                        </div>
                    </header>
                    <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="pickup-queue" tabindex="0">
                        <asp:GridView ID="PickupQueueGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                            CssClass="table table-sm align-middle admin-table rental-queue-table" GridLines="None"
                            OnRowDataBound="PickupQueueGrid_RowDataBound">
                            <HeaderStyle CssClass="table-light" />
                            <EmptyDataTemplate><div class="rental-empty"><h3>No matching reservations</h3><p>Try switching the schedule tab or clearing the search filter.</p></div></EmptyDataTemplate>
                            <Columns>
                                    <asp:TemplateField HeaderStyle-CssClass="pickup-check-col" ItemStyle-CssClass="pickup-check-col">
                                        <HeaderTemplate>
                                            <input type="checkbox" class="form-check-input" data-batch-select-all="true" aria-label="Select all reservations on this page" />
                                        </HeaderTemplate>
                                        <ItemTemplate>
                                            <input type="checkbox" class="form-check-input" name="batchCancelIds" value="<%#: Eval("ReservationID") %>"
                                                data-batch-item="true" aria-label="Select reservation #<%#: Eval("ReservationID") %>" />
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:BoundField DataField="ReservationID" HeaderText="Reservation ID" />
                                    <asp:BoundField DataField="CustomerName" HeaderText="Customer" />
                                    <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" />
                                    <asp:TemplateField HeaderText="Planned pickup">
                                        <ItemTemplate>
                                            <div class="pickup-schedule-cell">
                                                <span><%#: FormatDateTime(Eval("PlannedPickupAt")) %></span>
                                                <span class="admin-pill <%# ScheduleClass(Eval("PlannedPickupAt"), Eval("PlannedReturnAt")) %>"><%#: ScheduleLabel(Eval("PlannedPickupAt"), Eval("PlannedReturnAt")) %></span>
                                            </div>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Planned return">
                                        <ItemTemplate><%#: FormatDateTime(Eval("PlannedReturnAt")) %></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="License">
                                        <ItemTemplate><span class="admin-pill <%# LicenseClass(Eval("LicenseNumber"), Eval("LicenseIssueDate"), Eval("LicenseExpiryDate")) %>"><%#: LicenseLabel(Eval("LicenseNumber"), Eval("LicenseIssueDate"), Eval("LicenseExpiryDate")) %></span></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Readiness">
                                        <ItemTemplate><span class="admin-pill fleet-status <%# StatusClass(Eval("OperationalStatus")) %>"><%#: StatusLabel(Eval("OperationalStatus")) %></span></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Action">
                                        <ItemTemplate>
                                            <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary queue-selection"
                                                NavigateUrl='<%# QueueSelectionUrl((int)Eval("ReservationID")) %>'
                                                aria-current='<%# IsQueueSelection((int)Eval("ReservationID")) ? "true" : "false" %>'
                                                Text='<%# IsQueueSelection((int)Eval("ReservationID")) ? "Selected" : "Select" %>' />
                                        </ItemTemplate>
                                    </asp:TemplateField>
                            </Columns>
                        </asp:GridView>
                    </div>
                    <rental:RentalPagerBar ID="QueuePager" runat="server" AriaLabel="Pickup queue pages" />
                    <dialog id="batch-cancel-dialog" class="confirm-dialog" aria-labelledby="batch-cancel-title">
                        <div class="confirm-dialog-body">
                            <h3 id="batch-cancel-title">Cancel selected reservations?</h3>
                            <p>You are about to atomically cancel <strong data-batch-dialog-count="true">0</strong> confirmed reservation(s). This releases the vehicles for new bookings and cannot be undone.</p>
                            <div class="confirm-dialog-actions">
                                <button type="button" class="btn btn-outline-secondary" data-close-dialog="true">Keep reservations</button>
                                <asp:Button ID="BatchCancelConfirmButton" runat="server" Text="Cancel reservations" CssClass="btn btn-danger"
                                    OnClick="BatchCancelConfirmButton_Click" formnovalidate="formnovalidate" />
                            </div>
                        </div>
                    </dialog>
                </section>
            </asp:PlaceHolder>

            <div class="rental-editor-anchor" id="pickup-handover">
                <asp:Panel ID="FormPanel" runat="server" Visible="false" CssClass="workspace-card rental-form-card rental-handover" DefaultButton="PickupButton">
                    <h2>Pick-up Handover Form</h2>
                    <p class="rental-form-context"><asp:Literal ID="ReservationHeading" runat="server" Mode="Encode" /></p>
                    <div class="rental-inspection-layout">
                        <section class="rental-inspection-summary" aria-label="Selected vehicle and reservation">
                            <h3>Selected vehicle and reservation</h3>
                            <dl class="rental-reading-summary">
                                <div><dt>Customer</dt><dd><asp:Literal ID="CustomerName" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Vehicle plate</dt><dd><asp:Literal ID="RegistrationPlate" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Planned pickup</dt><dd><asp:Literal ID="PlannedPickup" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Planned return</dt><dd><asp:Literal ID="PlannedReturn" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Last recorded odometer</dt><dd><asp:Literal ID="RecordedOdometer" runat="server" Mode="Encode" /></dd></div>
                                <div>
                                    <dt>Driver&rsquo;s license</dt>
                                    <dd class="pickup-license-summary">
                                        <span class="admin-pill <%: SelectedLicenseClass %>"><asp:Literal ID="SelectedLicenseStatus" runat="server" Mode="Encode" /></span>
                                        <asp:Literal ID="SelectedLicenseDetail" runat="server" Mode="Encode" />
                                        <asp:HyperLink ID="UpdateLicenseLink" runat="server" Visible="false" CssClass="pickup-license-link">Update customer license &rarr;</asp:HyperLink>
                                    </dd>
                                </div>
                            </dl>
                        </section>
                        <section>
                            <h3>Handover readings</h3>
                            <div class="rental-fields">
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="OdometerInput" CssClass="form-label" Text="Pickup odometer (km)" />
                                    <asp:TextBox ID="OdometerInput" runat="server" TextMode="Number" min="0" max="2147483647" step="1" CssClass="form-control" />
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="FuelInput" CssClass="form-label" Text="Fuel level (%)" />
                                    <asp:TextBox ID="FuelInput" runat="server" TextMode="Number" min="0" max="100" step="0.01" CssClass="form-control" />
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="PickupTimeInput" CssClass="form-label" Text="Actual pickup time (optional)" />
                                    <asp:TextBox ID="PickupTimeInput" runat="server" TextMode="DateTimeLocal" step="1" CssClass="form-control"
                                        aria-describedby="pickup-time-help" />
                                    <p id="pickup-time-help" class="form-text mb-0">Leave blank to record the current time.</p>
                                </div>
                                <div class="rental-field-wide">
                                    <asp:Label runat="server" AssociatedControlID="NotesInput" CssClass="form-label" Text="Condition notes (optional)" />
                                    <asp:TextBox ID="NotesInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control" aria-describedby="pickup-notes-help" />
                                    <p id="pickup-notes-help" class="form-text mb-0">Up to 500 characters.</p>
                                </div>
                            </div>
                        </section>
                    </div>
                    <div class="admin-form-actions">
                        <asp:Button ID="PickupButton" runat="server" Text="Confirm pickup" CssClass="btn btn-primary" OnClick="PickupButton_Click" />
                        <asp:HyperLink ID="BackToQueueLink" runat="server" NavigateUrl="~/VehiclePickup" CssClass="btn btn-outline-secondary">Back to pickup queue</asp:HyperLink>
                    </div>
                </asp:Panel>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
