<%@ Page Title="Fleet Vehicles" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="FleetVehicles.aspx.cs" Inherits="CarRental.Web.FleetVehicles" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Vehicle management is available to fleet staff.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="FleetContent" runat="server" Visible="false">
            <header class="workspace-page-heading admin-page-heading">
                <div>
                    <h1>Fleet Vehicles</h1>
                    <p>Manage vehicle details and operational status.</p>
                </div>
                <asp:HyperLink ID="RegisterVehicleLink" runat="server" NavigateUrl="~/FleetVehicles?mode=new#fleet-editor"
                    CssClass="btn btn-primary">Register vehicle</asp:HyperLink>
            </header>
            <asp:Label ID="StatusMessage" runat="server" Visible="false" role="status" CssClass="alert rental-success d-block" />
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <div class="admin-workspace fleet-workspace">
                <asp:PlaceHolder ID="ListPanel" runat="server" Visible="false">
                    <section class="workspace-card admin-list-card fleet-directory" aria-labelledby="fleet-directory" data-server-search="true">
                        <header class="admin-card-heading directory-search-heading">
                            <h2 id="fleet-directory">Fleet directory</h2>
                            <asp:Panel runat="server" CssClass="directory-search-form" DefaultButton="SearchButton">
                                <asp:TextBox ID="SearchInput" runat="server" TextMode="Search" MaxLength="100" CssClass="form-control directory-search-input"
                                    placeholder="Search plate, make, model, category or status..." aria-label="Search fleet vehicles by plate, make, model, category or status" />
                                <asp:Button ID="SearchButton" runat="server" Text="Search" CssClass="btn btn-outline-secondary"
                                    OnClick="SearchButton_Click" formnovalidate="formnovalidate" />
                                <asp:HyperLink ID="ClearSearchLink" runat="server" Visible="false" NavigateUrl="~/FleetVehicles" CssClass="btn btn-outline-secondary">Clear</asp:HyperLink>
                            </asp:Panel>
                        </header>
                        <rental:RentalPagerBar ID="FleetTopBar" runat="server" Sticky="false" ShowNavigation="false" CssClass="rental-pager-top" />
                        <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="fleet-directory" tabindex="0">
                            <asp:GridView ID="FleetGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                                CssClass="table table-sm align-middle admin-table fleet-table" GridLines="None">
                                <HeaderStyle CssClass="table-light" />
                                <EmptyDataTemplate><div class="rental-empty"><h3>No matching vehicles</h3><p>Try a different search term or register a new vehicle.</p></div></EmptyDataTemplate>
                                <Columns>
                                    <asp:TemplateField HeaderText="Photo" HeaderStyle-CssClass="fleet-photo-heading">
                                        <ItemTemplate>
                                            <rental:VehiclePhoto runat="server" CssClass="fleet-thumbnail"
                                                Make='<%# Eval("Make") %>' Model='<%# Eval("Model") %>'
                                                ModelYear='<%# Convert.ToInt32(Eval("ModelYear")) %>' Category='<%# Eval("CategoryName") %>' />
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Plate" HeaderStyle-CssClass="fleet-plate-col" ItemStyle-CssClass="fleet-plate-col">
                                        <ItemTemplate><strong><%#: Eval("RegistrationPlate") %></strong></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Make / Model / Year">
                                        <ItemTemplate><%#: Eval("Make") %> <%#: Eval("Model") %> <span class="rental-record-id"><%#: Eval("ModelYear") %></span></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:BoundField DataField="CategoryName" HeaderText="Category" />
                                    <asp:TemplateField HeaderText="Status">
                                        <ItemTemplate><span class="admin-pill fleet-status <%# StatusClass(Eval("StatusLabel")) %>"><%#: Eval("StatusLabel") %></span></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Actions" HeaderStyle-CssClass="admin-action-heading">
                                        <ItemTemplate>
                                            <div class="admin-row-actions">
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary admin-icon-btn"
                                                    NavigateUrl='<%# VehicleUrl((int)Eval("VehicleID")) %>'
                                                    ToolTip="Edit vehicle" aria-label='<%# "Edit " + Eval("RegistrationPlate") %>'>
                                                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17 3a2.85 2.83 0 1 1 4 4L7.5 20.5 2 22l1.5-5.5Z"/><path d="m15 5 4 4"/></svg>
                                                </asp:HyperLink>
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-danger admin-action-icon-label"
                                                    NavigateUrl='<%# VehicleUrl((int)Eval("VehicleID"), true) %>'
                                                    Visible='<%# !string.Equals(Eval("StatusLabel") as string, "Retired", StringComparison.Ordinal) %>'
                                                    ToolTip="Retire vehicle" aria-label='<%# "Retire " + Eval("RegistrationPlate") %>'>
                                                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/><line x1="10" y1="11" x2="10" y2="17"/><line x1="14" y1="11" x2="14" y2="17"/></svg>
                                                    <span>Retire</span>
                                                </asp:HyperLink>
                                            </div>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                        <rental:RentalPagerBar ID="FleetPager" runat="server" AriaLabel="Fleet list pages" Sticky="false" ShowSummary="false" ShowPageSize="false" CssClass="rental-pager-centered" />
                    </section>
                </asp:PlaceHolder>

                <div class="rental-editor-anchor" id="fleet-editor">
                    <% if (EditorPanel.Visible || RetirePanel.Visible) { %>
                        <section class="workspace-card rental-form-card">
                            <asp:Panel ID="EditorPanel" runat="server" Visible="false" DefaultButton="SaveButton">
                                <h2><asp:Literal ID="EditorHeading" runat="server" Mode="Encode" /></h2>
                                <div class="rental-fields">
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="PlateInput" CssClass="form-label" Text="Registration plate" />
                                        <asp:TextBox ID="PlateInput" runat="server" CssClass="form-control" MaxLength="20" />
                                    </div>
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="MakeInput" CssClass="form-label" Text="Make" />
                                        <asp:TextBox ID="MakeInput" runat="server" CssClass="form-control" MaxLength="60" />
                                    </div>
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="ModelInput" CssClass="form-label" Text="Model" />
                                        <asp:TextBox ID="ModelInput" runat="server" CssClass="form-control" MaxLength="60" />
                                    </div>
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="YearInput" CssClass="form-label" Text="Model year" />
                                        <asp:TextBox ID="YearInput" runat="server" TextMode="Number" min="1" max="32767" step="1" CssClass="form-control" />
                                    </div>
                                    <div class="rental-field-wide">
                                        <asp:Label runat="server" AssociatedControlID="CategoryInput" CssClass="form-label" Text="Vehicle category" />
                                        <asp:DropDownList ID="CategoryInput" runat="server" CssClass="form-select" required="required" />
                                    </div>
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="OdometerInput" CssClass="form-label" Text="Odometer (km)" />
                                        <asp:TextBox ID="OdometerInput" runat="server" TextMode="Number" min="0" max="2147483647" step="1"
                                            CssClass="form-control" aria-describedby="fleet-odometer-help" />
                                        <p id="fleet-odometer-help" class="form-text mb-0"><asp:Literal ID="OdometerHint" runat="server" Mode="Encode" /></p>
                                    </div>
                                    <div class="rental-field">
                                        <asp:Label runat="server" AssociatedControlID="StatusInput" CssClass="form-label" Text="Operational status" />
                                        <asp:DropDownList ID="StatusInput" runat="server" CssClass="form-select">
                                            <asp:ListItem Value="ACTIVE" Text="Active" />
                                            <asp:ListItem Value="OUT_OF_SERVICE" Text="Out of service" />
                                            <asp:ListItem Value="RETIRED" Text="Retired" />
                                        </asp:DropDownList>
                                    </div>
                                </div>
                                <asp:PlaceHolder ID="EditActions" runat="server">
                                    <div class="admin-form-actions">
                                        <asp:Button ID="SaveButton" runat="server" Text="Save vehicle" CssClass="btn btn-primary" OnClick="SaveButton_Click" />
                                        <asp:HyperLink ID="CancelEditLink" runat="server" NavigateUrl="~/FleetVehicles" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                                        <asp:HyperLink ID="RetireLink" runat="server" Visible="false" CssClass="btn btn-outline-danger">Retire vehicle</asp:HyperLink>
                                    </div>
                                </asp:PlaceHolder>
                            </asp:Panel>

                            <asp:PlaceHolder ID="RetirePanel" runat="server" Visible="false">
                                <section class="admin-alert fleet-retirement" aria-labelledby="fleet-retirement-heading">
                                    <h2 id="fleet-retirement-heading">Retire Vehicle Confirmation</h2>
                                    <p>Retire <strong><asp:Literal ID="VehicleToRetire" runat="server" Mode="Encode" /></strong>? It will stay in the fleet directory with the Retired status.</p>
                                    <div class="admin-form-actions">
                                        <asp:Button ID="ConfirmRetireButton" runat="server" Text="Confirm retirement" CssClass="btn btn-danger"
                                            OnClick="ConfirmRetireButton_Click" formnovalidate="formnovalidate" />
                                        <asp:HyperLink ID="CancelRetireLink" runat="server" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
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
