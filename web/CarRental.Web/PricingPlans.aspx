<%@ Page Title="Pricing plans" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="PricingPlans.aspx.cs" Inherits="CarRental.Web.PricingPlans" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <h1>Access denied</h1>
            <p>Pricing plan management is available to branch administrators.</p>
            <asp:HyperLink runat="server" NavigateUrl="~/">Back to dashboard</asp:HyperLink>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="PricingContent" runat="server" Visible="false">
            <header class="workspace-page-heading admin-page-heading">
                <div>
                    <h1>Pricing Plans</h1>
                    <p>Set daily rates and effective dates by vehicle category.</p>
                </div>
                <asp:HyperLink runat="server" NavigateUrl="~/PricingPlans?mode=new#pricing-editor"
                    CssClass="btn btn-primary">Add pricing plan</asp:HyperLink>
            </header>
            <asp:Label ID="StatusMessage" runat="server" Visible="false" role="status" CssClass="alert alert-success d-block" />

            <div class="admin-workspace admin-pricing-workspace">
                <asp:PlaceHolder ID="ListPanel" runat="server" Visible="false">
                    <section class="workspace-card admin-list-card" aria-labelledby="pricing-directory">
                        <header class="admin-card-heading"><h2 id="pricing-directory">Current and scheduled plans</h2></header>
                        <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="pricing-directory" tabindex="0">
                            <asp:GridView ID="PricingGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                                CssClass="paged-table table table-sm align-middle admin-table" GridLines="None" EmptyDataText="No pricing plans are available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:BoundField DataField="CategoryName" HeaderText="Category" />
                                    <asp:BoundField DataField="DailyRate" HeaderText="Daily rate" DataFormatString="{0:N2}" />
                                    <asp:BoundField DataField="RateStartDate" HeaderText="Start date" DataFormatString="{0:yyyy-MM-dd}" />
                                    <asp:TemplateField HeaderText="End date (exclusive)">
                                        <ItemTemplate>
                                            <asp:PlaceHolder runat="server" Visible='<%# Eval("RateEndDate") == DBNull.Value %>'>
                                                <span class="admin-pill admin-open-ended">Open-ended</span>
                                            </asp:PlaceHolder>
                                            <asp:Literal runat="server" Mode="Encode" Text='<%# Eval("RateEndDate", "{0:yyyy-MM-dd}") %>' />
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Actions" HeaderStyle-CssClass="admin-action-heading">
                                        <ItemTemplate>
                                            <div class="admin-row-actions">
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary"
                                                    NavigateUrl='<%# Eval("PricingPlanID", "~/PricingPlans?id={0}#pricing-editor") %>' Text="Edit" />
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-danger"
                                                    NavigateUrl='<%# Eval("PricingPlanID", "~/PricingPlans?id={0}&mode=delete#pricing-editor") %>' Text="Delete" />
                                            </div>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                    </section>
                </asp:PlaceHolder>

                <% if (EditorPanel.Visible || DeletePanel.Visible || ErrorMessage.Visible) { %>
                    <section class="workspace-card admin-editor-card" id="pricing-editor" aria-label="Pricing Plans editor">
                        <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />
                        <asp:Panel ID="EditorPanel" runat="server" Visible="false" DefaultButton="SaveButton">
                            <h2><asp:Literal ID="EditorHeading" runat="server" Mode="Encode" /></h2>
                            <div class="admin-settings">
                                <div>
                                    <asp:PlaceHolder ID="CategoryPicker" runat="server" Visible="false">
                                        <asp:Label runat="server" AssociatedControlID="CategoryInput" CssClass="form-label" Text="Vehicle category" />
                                        <asp:DropDownList ID="CategoryInput" runat="server" CssClass="form-select" AppendDataBoundItems="true"
                                            DataTextField="CategoryName" DataValueField="VehicleCategoryID">
                                            <asp:ListItem Value="" Text="Choose a category" />
                                        </asp:DropDownList>
                                    </asp:PlaceHolder>
                                    <asp:PlaceHolder ID="FixedCategory" runat="server" Visible="false">
                                        <div class="form-label">Vehicle category</div>
                                        <strong><asp:Literal ID="CategoryName" runat="server" Mode="Encode" /></strong>
                                    </asp:PlaceHolder>
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="RateInput" CssClass="form-label" Text="Daily rate" />
                                    <asp:TextBox ID="RateInput" runat="server" TextMode="Number" min="0.01" max="9999999999.99" step="0.01" CssClass="form-control" />
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="StartDateInput" CssClass="form-label" Text="Start date" />
                                    <asp:TextBox ID="StartDateInput" runat="server" TextMode="Date" CssClass="form-control" />
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="EndDateInput" CssClass="form-label" Text="End date (exclusive)" />
                                    <asp:TextBox ID="EndDateInput" runat="server" TextMode="Date" CssClass="form-control" aria-describedby="price-end-help" />
                                    <p id="price-end-help" class="form-text mb-0">Leave blank for an open-ended plan.</p>
                                </div>
                            </div>
                            <asp:PlaceHolder ID="ClosePreviousOption" runat="server" Visible="false">
                                <div class="admin-check-option">
                                    <asp:CheckBox ID="ClosePreviousInput" runat="server" CssClass="admin-checkbox"
                                        Text="Close previous open-ended plan automatically" />
                                    <p class="form-text">Ends the previous plan on the new start date.</p>
                                </div>
                            </asp:PlaceHolder>
                            <div class="admin-form-actions">
                                <asp:Button ID="SaveButton" runat="server" Text="Save pricing plan" CssClass="btn btn-primary" OnClick="SaveButton_Click" />
                                <asp:HyperLink runat="server" NavigateUrl="~/PricingPlans" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                                <asp:HyperLink ID="DeleteLink" runat="server" Visible="false" CssClass="btn btn-outline-danger">Delete pricing plan</asp:HyperLink>
                            </div>
                        </asp:Panel>

                        <asp:PlaceHolder ID="DeletePanel" runat="server" Visible="false">
                            <h2>Delete pricing plan?</h2>
                            <p class="admin-confirm-copy">Delete <strong><asp:Literal ID="PlanToDelete" runat="server" Mode="Encode" /></strong>?</p>
                            <div class="admin-form-actions">
                                <asp:Button ID="ConfirmDeleteButton" runat="server" Text="Confirm deletion" CssClass="btn btn-danger" OnClick="ConfirmDeleteButton_Click" />
                                <asp:HyperLink ID="CancelDeleteLink" runat="server" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                            </div>
                        </asp:PlaceHolder>
                    </section>
                <% } %>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
