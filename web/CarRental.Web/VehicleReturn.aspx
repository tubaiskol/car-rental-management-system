<%@ Page Title="Vehicle Return" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="VehicleReturn.aspx.cs" Inherits="CarRental.Web.VehicleReturn" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Vehicle return is available to rental agents.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="ReturnContent" runat="server" Visible="false">
            <header class="workspace-page-heading">
                <h1>Vehicle Return</h1>
                <p>Select an open rental to record fuel, odometer and vehicle condition.</p>
            </header>
            <asp:PlaceHolder ID="SuccessPanel" runat="server" Visible="false">
                <section class="alert rental-success workflow-feedback" role="status" tabindex="-1">
                    <h2 class="h5">Return completed</h2>
                    <p class="mb-0"><asp:Literal ID="SuccessMessage" runat="server" Mode="Encode" /></p>
                </section>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="RollbackPanel" runat="server" Visible="false">
                <section class="alert admin-alert workflow-feedback" role="alert" tabindex="-1">
                    <h2 class="h5">Return rolled back</h2>
                    <p><asp:Literal ID="RollbackReason" runat="server" Mode="Encode" /></p>
                    <p class="mb-0">This attempt saved no return inspection, odometer change or damage report.</p>
                </section>
            </asp:PlaceHolder>
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <asp:PlaceHolder ID="QueuePanel" runat="server" Visible="false">
                <section class="workspace-card admin-list-card rental-queue" aria-labelledby="return-queue">
                    <header class="admin-card-heading rental-queue-heading">
                        <h2 id="return-queue">Open Rentals Queue</h2>
                        <div class="rental-size">
                            <asp:Label runat="server" AssociatedControlID="QueuePageSize" CssClass="form-label" Text="Rows per page" />
                            <asp:DropDownList ID="QueuePageSize" runat="server" CssClass="form-select" AutoPostBack="true"
                                OnSelectedIndexChanged="QueuePageSize_Changed">
                                <asp:ListItem Value="15" Text="15" />
                                <asp:ListItem Value="25" Text="25" />
                                <asp:ListItem Value="50" Text="50" />
                            </asp:DropDownList>
                        </div>
                    </header>
                    <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="return-queue" tabindex="0">
                        <asp:GridView ID="ReturnQueueGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                            CssClass="table table-sm align-middle admin-table rental-queue-table" GridLines="None">
                            <HeaderStyle CssClass="table-light" />
                            <EmptyDataTemplate><div class="rental-empty"><h3>No rentals waiting for return</h3></div></EmptyDataTemplate>
                            <Columns>
                                    <asp:BoundField DataField="RentalID" HeaderText="Rental ID" />
                                    <asp:BoundField DataField="CustomerName" HeaderText="Customer" />
                                    <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" />
                                    <asp:TemplateField HeaderText="Actual pickup">
                                        <ItemTemplate><%#: FormatDateTime(Eval("ActualPickupAt")) %></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Planned return">
                                        <ItemTemplate><%#: FormatDateTime(Eval("PlannedReturnAt")) %></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Action">
                                        <ItemTemplate>
                                            <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary queue-selection"
                                                NavigateUrl='<%# QueueSelectionUrl((int)Eval("RentalID")) %>'
                                                aria-current='<%# IsQueueSelection((int)Eval("RentalID")) ? "true" : "false" %>'
                                                Text='<%# IsQueueSelection((int)Eval("RentalID")) ? "Selected" : "Select" %>' />
                                        </ItemTemplate>
                                    </asp:TemplateField>
                            </Columns>
                        </asp:GridView>
                    </div>
                    <% if (QueuePages.HasPages) { %>
                        <footer class="rental-pager-footer">
                            <p role="status"><asp:Literal ID="QueueRange" runat="server" Mode="Encode" /></p>
                            <nav class="rental-pager" aria-label="Return queue pages">
                                <rental:RentalPageNumbers ID="QueuePages" runat="server" ShowEdges="true" />
                            </nav>
                        </footer>
                    <% } %>
                </section>
            </asp:PlaceHolder>

            <div class="rental-editor-anchor" id="return-inspection">
                <asp:Panel ID="FormPanel" runat="server" Visible="false" CssClass="workspace-card rental-form-card rental-handover" DefaultButton="ReturnButton">
                    <h2>Return Inspection Form</h2>
                    <p class="rental-form-context"><asp:Literal ID="RentalHeading" runat="server" Mode="Encode" /></p>
                    <div class="rental-inspection-layout">
                        <section class="rental-inspection-summary" aria-label="Pick-up Values">
                            <h3>Pick-up Values</h3>
                            <dl class="rental-reading-summary">
                                <div><dt>Customer</dt><dd><asp:Literal ID="CustomerName" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Vehicle plate</dt><dd><asp:Literal ID="RegistrationPlate" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Actual pickup</dt><dd><asp:Literal ID="ActualPickup" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Planned return</dt><dd><asp:Literal ID="PlannedReturn" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Pickup odometer (km)</dt><dd><asp:Literal ID="PickupOdometer" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Pickup fuel (%)</dt><dd><asp:Literal ID="PickupFuel" runat="server" Mode="Encode" /></dd></div>
                            </dl>
                        </section>
                        <section>
                            <h3>Return Inputs</h3>
                            <div class="rental-fields">
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="OdometerInput" CssClass="form-label" Text="Return odometer (km)" />
                                    <asp:TextBox ID="OdometerInput" runat="server" TextMode="Number" min="0" max="2147483647" step="1" CssClass="form-control" data-return-odometer="true" />
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="FuelInput" CssClass="form-label" Text="Fuel level (%)" />
                                    <asp:TextBox ID="FuelInput" runat="server" TextMode="Number" min="0" max="100" step="0.01" CssClass="form-control" data-return-fuel="true" />
                                </div>
                                <div class="rental-field-wide return-live-preview" data-return-preview="true" hidden>
                                    <div class="return-preview-metric">
                                        <span>Estimated distance</span>
                                        <output data-return-distance="true" aria-live="polite">&mdash;</output>
                                    </div>
                                    <div class="return-preview-metric">
                                        <span>Fuel difference</span>
                                        <output data-return-fuel-diff="true" aria-live="polite">&mdash;</output>
                                    </div>
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="ReturnTimeInput" CssClass="form-label" Text="Actual return time (optional)" />
                                    <asp:TextBox ID="ReturnTimeInput" runat="server" TextMode="DateTimeLocal" step="1" CssClass="form-control"
                                        aria-describedby="return-time-help" />
                                    <p id="return-time-help" class="form-text mb-0">Leave blank to record the current time.</p>
                                </div>
                                <div class="rental-field-wide">
                                    <asp:Label runat="server" AssociatedControlID="NotesInput" CssClass="form-label" Text="Condition notes (optional)" />
                                    <asp:TextBox ID="NotesInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control" aria-describedby="return-notes-help" />
                                    <p id="return-notes-help" class="form-text mb-0">Up to 500 characters.</p>
                                </div>
                            </div>
                        </section>
                    </div>
                    <div class="rental-damage">
                        <asp:Label runat="server" AssociatedControlID="DamageInput" CssClass="form-label" Text="Damage description (optional)" />
                        <asp:TextBox ID="DamageInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control" aria-describedby="return-damage-help" />
                        <p id="return-damage-help" class="form-text">Enter up to 1,000 characters to create a damage report.</p>
                    </div>
                    <div class="admin-form-actions">
                        <asp:Button ID="ReturnButton" runat="server" Text="Confirm return" CssClass="btn btn-primary" OnClick="ReturnButton_Click" />
                        <asp:HyperLink runat="server" NavigateUrl="~/VehicleReturn" CssClass="btn btn-outline-secondary">Back to return queue</asp:HyperLink>
                    </div>
                </asp:Panel>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
