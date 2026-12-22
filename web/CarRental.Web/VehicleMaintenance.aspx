<%@ Page Title="Vehicle Maintenance" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="VehicleMaintenance.aspx.cs" Inherits="CarRental.Web.VehicleMaintenance" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Vehicle maintenance management is available to fleet staff.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="MaintenanceContent" runat="server" Visible="false">
            <header class="workspace-page-heading admin-page-heading">
                <div>
                    <h1>Vehicle Maintenance</h1>
                    <p>Schedule, update and complete fleet service and repair visits.</p>
                </div>
                <asp:HyperLink ID="ScheduleVisitLink" runat="server" NavigateUrl="~/VehicleMaintenance?mode=new#maintenance-editor"
                    CssClass="btn btn-primary">Schedule maintenance</asp:HyperLink>
            </header>
            <asp:Label ID="StatusMessage" runat="server" Visible="false" role="status" CssClass="alert rental-success d-block" />
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <div class="admin-workspace fleet-workspace">
                <asp:PlaceHolder ID="ListPanel" runat="server" Visible="false">
                    <section class="workspace-card admin-list-card fleet-directory" aria-labelledby="maintenance-directory" data-server-search="true">
                        <header class="admin-card-heading pickup-queue-header">
                            <div class="pickup-queue-top">
                                <h2 id="maintenance-directory">Maintenance directory</h2>
                                <asp:Panel runat="server" CssClass="directory-search-form" DefaultButton="SearchButton">
                                    <asp:TextBox ID="SearchInput" runat="server" TextMode="Search" MaxLength="100" CssClass="form-control directory-search-input"
                                        placeholder="Search plate, reason or visit ID..." aria-label="Search maintenance visits by plate, reason or visit ID" />
                                    <asp:Button ID="SearchButton" runat="server" Text="Search" CssClass="btn btn-outline-secondary"
                                        OnClick="SearchButton_Click" formnovalidate="formnovalidate" />
                                    <asp:HyperLink ID="ClearSearchLink" runat="server" Visible="false" NavigateUrl="~/VehicleMaintenance" CssClass="btn btn-outline-secondary">Clear</asp:HyperLink>
                                </asp:Panel>
                            </div>
                            <nav class="pickup-bucket-tabs" aria-label="Maintenance status filter">
                                <asp:HyperLink ID="AllStatusLink" runat="server" CssClass="pickup-bucket-tab" />
                                <asp:HyperLink ID="OpenStatusLink" runat="server" CssClass="pickup-bucket-tab" />
                                <asp:HyperLink ID="CompletedStatusLink" runat="server" CssClass="pickup-bucket-tab" />
                            </nav>
                        </header>
                        <rental:RentalPagerBar ID="MaintenanceTopBar" runat="server" Sticky="false" ShowNavigation="false" CssClass="rental-pager-top" />
                        <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="maintenance-directory" tabindex="0">
                            <asp:GridView ID="MaintenanceGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                                CssClass="table table-sm align-middle admin-table fleet-table" GridLines="None">
                                <HeaderStyle CssClass="table-light" />
                                <EmptyDataTemplate><div class="rental-empty"><h3>No matching maintenance visits</h3><p>Try a different search or filter, or schedule a new service visit.</p></div></EmptyDataTemplate>
                                <Columns>
                                    <asp:TemplateField HeaderText="Plate" HeaderStyle-CssClass="fleet-plate-col" ItemStyle-CssClass="fleet-plate-col">
                                        <ItemTemplate><strong><%#: Eval("RegistrationPlate") %></strong></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:BoundField DataField="Reason" HeaderText="Reason" />
                                    <asp:TemplateField HeaderText="Planned window">
                                        <ItemTemplate>
                                            <span><%#: FormatDateTime(Eval("PlannedStartAt")) %></span>
                                            <span class="rental-record-id">to <%#: FormatDateTime(Eval("PlannedEndAt")) %></span>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Status">
                                        <ItemTemplate>
                                            <span class="admin-pill fleet-status <%# Eval("ActualEndAt") == DBNull.Value ? "fleet-out-of-service" : "fleet-active" %>">
                                                <%#: Eval("ActualEndAt") == DBNull.Value ? "Scheduled" : "Completed" %>
                                            </span>
                                            <asp:PlaceHolder runat="server" Visible='<%# Eval("ActualEndAt") != DBNull.Value %>'>
                                                <span class="rental-record-id"><%#: FormatDateTime(Eval("ActualEndAt")) %></span>
                                            </asp:PlaceHolder>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Service cost">
                                        <ItemTemplate><%#: FormatCurrency(Eval("ServiceCost")) %></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Actions" HeaderStyle-CssClass="admin-action-heading">
                                        <ItemTemplate>
                                            <div class="admin-row-actions maintenance-row-actions">
                                                <asp:PlaceHolder runat="server" Visible='<%# Eval("ActualEndAt") == DBNull.Value %>'>
                                                    <div class="maintenance-row-icons">
                                                        <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary admin-icon-btn"
                                                            NavigateUrl='<%# VisitUrl((int)Eval("VehicleMaintenanceID")) %>'
                                                            ToolTip="Edit visit" aria-label='<%# "Edit maintenance visit #" + Eval("VehicleMaintenanceID") %>'>
                                                            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17 3a2.85 2.83 0 1 1 4 4L7.5 20.5 2 22l1.5-5.5Z"/><path d="m15 5 4 4"/></svg>
                                                        </asp:HyperLink>
                                                        <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-danger admin-icon-btn"
                                                            NavigateUrl='<%# VisitUrl((int)Eval("VehicleMaintenanceID"), "delete") %>'
                                                            ToolTip="Delete visit" aria-label='<%# "Delete maintenance visit #" + Eval("VehicleMaintenanceID") %>'>
                                                            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/><line x1="10" y1="11" x2="10" y2="17"/><line x1="14" y1="11" x2="14" y2="17"/></svg>
                                                        </asp:HyperLink>
                                                    </div>
                                                    <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-success admin-action-icon-label"
                                                        NavigateUrl='<%# VisitUrl((int)Eval("VehicleMaintenanceID"), "complete") %>'
                                                        ToolTip="Complete visit" aria-label='<%# "Complete maintenance visit #" + Eval("VehicleMaintenanceID") %>'>
                                                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M22 11.08V12a10 10 0 1 1-5.93-9.14"/><polyline points="22 4 12 14.01 9 11.01"/></svg>
                                                        <span>Complete</span>
                                                    </asp:HyperLink>
                                                </asp:PlaceHolder>
                                                <asp:PlaceHolder runat="server" Visible='<%# Eval("ActualEndAt") != DBNull.Value %>'>
                                                    <span class="maintenance-recorded-label">Recorded</span>
                                                </asp:PlaceHolder>
                                            </div>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                        <rental:RentalPagerBar ID="MaintenancePager" runat="server" AriaLabel="Maintenance list pages" Sticky="false" ShowSummary="false" ShowPageSize="false" CssClass="rental-pager-centered" />
                    </section>
                </asp:PlaceHolder>

                <div class="rental-editor-anchor" id="maintenance-editor">
                    <% if (EditorPanel.Visible || CompletePanel.Visible || DeletePanel.Visible) { %>
                        <section class="workspace-card rental-form-card">
                            <asp:Panel ID="EditorPanel" runat="server" Visible="false" DefaultButton="SaveButton">
                                <h2><asp:Literal ID="EditorHeading" runat="server" Mode="Encode" /></h2>
                                <div class="rental-fields">
                                    <asp:PlaceHolder ID="VehiclePicker" runat="server" Visible="false">
                                        <div class="rental-field-wide">
                                            <asp:Label runat="server" AssociatedControlID="VehicleInput" CssClass="form-label" Text="Vehicle" />
                                            <asp:DropDownList ID="VehicleInput" runat="server" CssClass="form-select" required="required" />
                                        </div>
                                    </asp:PlaceHolder>
                                    <asp:PlaceHolder ID="FixedVehicle" runat="server" Visible="false">
                                        <div class="rental-field-wide">
                                            <div class="form-label">Vehicle</div>
                                            <strong><asp:Literal ID="FixedVehiclePlate" runat="server" Mode="Encode" /></strong>
                                        </div>
                                    </asp:PlaceHolder>
                                    <div class="rental-field-wide">
                                        <asp:Label runat="server" AssociatedControlID="ReasonInput" CssClass="form-label" Text="Maintenance reason" />
                                        <asp:TextBox ID="ReasonInput" runat="server" CssClass="form-control" MaxLength="250"
                                            placeholder="e.g. Scheduled 30,000 km service, brake pad replacement" />
                                    </div>
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="PlannedStartInput" CssClass="form-label" Text="Planned start" />
                                        <asp:TextBox ID="PlannedStartInput" runat="server" TextMode="DateTimeLocal" step="60" CssClass="form-control" />
                                    </div>
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="PlannedEndInput" CssClass="form-label" Text="Planned end" />
                                        <asp:TextBox ID="PlannedEndInput" runat="server" TextMode="DateTimeLocal" step="60" CssClass="form-control" />
                                    </div>
                                </div>
                                <div class="admin-form-actions">
                                    <asp:Button ID="SaveButton" runat="server" Text="Save maintenance" CssClass="btn btn-primary" OnClick="SaveButton_Click" />
                                    <asp:HyperLink ID="CancelEditLink" runat="server" NavigateUrl="~/VehicleMaintenance" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                                    <asp:HyperLink ID="CompleteVisitLink" runat="server" Visible="false" CssClass="btn btn-outline-success">Complete visit</asp:HyperLink>
                                    <asp:HyperLink ID="DeleteVisitLink" runat="server" Visible="false" CssClass="btn btn-outline-danger">Delete</asp:HyperLink>
                                </div>
                            </asp:Panel>

                            <asp:Panel ID="CompletePanel" runat="server" Visible="false" DefaultButton="ConfirmCompleteButton">
                                <h2>Complete Maintenance Visit</h2>
                                <p class="rental-form-context"><asp:Literal ID="CompleteVisitSummary" runat="server" Mode="Encode" /></p>
                                <div class="rental-fields">
                                    <div class="rental-field-wide">
                                        <asp:Label runat="server" AssociatedControlID="ServiceCostInput" CssClass="form-label" Text="Service cost (&#8378;)" />
                                        <asp:TextBox ID="ServiceCostInput" runat="server" TextMode="Number" min="0" max="9999999999.99" step="0.01" CssClass="form-control" />
                                    </div>
                                    <div class="rental-field-wide">
                                        <asp:Label runat="server" AssociatedControlID="ActualEndInput" CssClass="form-label" Text="Actual completion time (optional)" />
                                        <asp:TextBox ID="ActualEndInput" runat="server" TextMode="DateTimeLocal" step="60" CssClass="form-control" aria-describedby="maint-actual-end-help" />
                                        <p id="maint-actual-end-help" class="form-text mb-0">Leave blank to record the current time. Cannot be in the future.</p>
                                    </div>
                                </div>
                                <div class="admin-form-actions">
                                    <asp:Button ID="ConfirmCompleteButton" runat="server" Text="Confirm completion" CssClass="btn btn-primary" OnClick="ConfirmCompleteButton_Click" />
                                    <asp:HyperLink ID="CancelCompleteLink" runat="server" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                                </div>
                            </asp:Panel>

                            <asp:PlaceHolder ID="DeletePanel" runat="server" Visible="false">
                                <section class="admin-alert fleet-retirement" aria-labelledby="maintenance-delete-heading">
                                    <h2 id="maintenance-delete-heading">Delete maintenance visit?</h2>
                                    <p>Are you sure you want to delete <strong><asp:Literal ID="VisitToDelete" runat="server" Mode="Encode" /></strong>? This action cannot be undone.</p>
                                    <div class="admin-form-actions">
                                        <asp:Button ID="ConfirmDeleteButton" runat="server" Text="Confirm deletion" CssClass="btn btn-danger"
                                            OnClick="ConfirmDeleteButton_Click" formnovalidate="formnovalidate" />
                                        <asp:HyperLink ID="CancelDeleteLink" runat="server" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                                    </div>
                                </section>
                            </asp:PlaceHolder>
                        </section>
                    <% } %>
                </div>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
