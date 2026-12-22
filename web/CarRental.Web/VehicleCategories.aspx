<%@ Page Title="Vehicle Categories" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="VehicleCategories.aspx.cs" Inherits="CarRental.Web.VehicleCategories" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Vehicle category management is available to branch administrators.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="CategoryContent" runat="server" Visible="false">
            <header class="workspace-page-heading admin-page-heading">
                <div>
                    <h1>Vehicle Categories</h1>
                    <p>Manage vehicle classifications and view representative fleet photos.</p>
                </div>
                <asp:HyperLink runat="server" NavigateUrl="~/VehicleCategories?mode=new#category-editor"
                    CssClass="btn btn-primary">Add category</asp:HyperLink>
            </header>
            <asp:Label ID="StatusMessage" runat="server" Visible="false" role="status" CssClass="alert alert-success d-block" />
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <div class="admin-workspace admin-category-workspace">
                <asp:PlaceHolder ID="ListPanel" runat="server" Visible="false">
                    <section class="workspace-card admin-list-card" aria-labelledby="category-directory">
                        <header class="admin-card-heading"><h2 id="category-directory">Category directory</h2></header>
                        <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="category-directory" tabindex="0">
                            <asp:GridView ID="CategoryGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                                CssClass="paged-table table table-sm align-middle admin-table" GridLines="None" EmptyDataText="No vehicle categories are available.">
                                <HeaderStyle CssClass="table-light" />
                                <Columns>
                                    <asp:TemplateField HeaderText="Photo" HeaderStyle-CssClass="admin-photo-heading">
                                        <ItemTemplate>
                                            <asp:Image runat="server" CssClass="category-thumbnail" AlternateText="Representative image"
                                                ImageUrl='<%# CategoryPhotoUrl(Eval("CategoryName")) %>' loading="lazy" decoding="async"
                                                Visible='<%# CategoryPhotoUrl(Eval("CategoryName")) != null %>' />
                                            <asp:PlaceHolder runat="server" Visible='<%# CategoryPhotoUrl(Eval("CategoryName")) == null %>'>
                                                <span class="category-thumbnail category-thumbnail-empty" role="img" aria-label="No representative image">&mdash;</span>
                                            </asp:PlaceHolder>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:BoundField DataField="VehicleCategoryID" HeaderText="Category ID" />
                                    <asp:BoundField DataField="CategoryName" HeaderText="Category name" />
                                    <asp:TemplateField HeaderText="Actions" HeaderStyle-CssClass="admin-action-heading">
                                        <ItemTemplate>
                                            <div class="admin-row-actions">
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary admin-icon-btn"
                                                    NavigateUrl='<%# Eval("VehicleCategoryID", "~/VehicleCategories?id={0}#category-editor") %>'
                                                    ToolTip="Edit category" aria-label='<%# "Edit " + Eval("CategoryName") %>'>
                                                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17 3a2.85 2.83 0 1 1 4 4L7.5 20.5 2 22l1.5-5.5Z"/><path d="m15 5 4 4"/></svg>
                                                </asp:HyperLink>
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-danger admin-icon-btn"
                                                    NavigateUrl='<%# Eval("VehicleCategoryID", "~/VehicleCategories?id={0}&mode=delete#category-editor") %>'
                                                    ToolTip="Delete category" aria-label='<%# "Delete " + Eval("CategoryName") %>'>
                                                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/><line x1="10" y1="11" x2="10" y2="17"/><line x1="14" y1="11" x2="14" y2="17"/></svg>
                                                </asp:HyperLink>
                                            </div>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                    </section>
                </asp:PlaceHolder>

                <% if (EditorPanel.Visible || DeletePanel.Visible) { %>
                    <section class="workspace-card admin-editor-card" id="category-editor" aria-label="Vehicle Categories editor">
                        <asp:Panel ID="EditorPanel" runat="server" Visible="false" DefaultButton="SaveButton">
                            <h2><asp:Literal ID="EditorHeading" runat="server" Mode="Encode" /></h2>
                            <div class="mb-3">
                                <asp:Label runat="server" AssociatedControlID="NameInput" CssClass="form-label" Text="Category name" />
                                <asp:TextBox ID="NameInput" runat="server" CssClass="form-control" MaxLength="60" />
                            </div>
                            <div class="admin-form-actions">
                                <asp:Button ID="SaveButton" runat="server" Text="Save category" CssClass="btn btn-primary" OnClick="SaveButton_Click" />
                                <asp:HyperLink runat="server" NavigateUrl="~/VehicleCategories" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                                <asp:HyperLink ID="DeleteLink" runat="server" Visible="false" CssClass="btn btn-outline-danger">Delete category</asp:HyperLink>
                            </div>
                        </asp:Panel>

                        <asp:PlaceHolder ID="DeletePanel" runat="server" Visible="false">
                            <h2>Delete category?</h2>
                            <p class="admin-confirm-copy">Are you sure you want to delete <strong><asp:Literal ID="CategoryToDelete" runat="server" Mode="Encode" /></strong>? This action cannot be undone.</p>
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
