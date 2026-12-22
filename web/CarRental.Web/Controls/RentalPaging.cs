using System;
using System.Collections.Generic;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    internal sealed class RentalPage
    {
        private static readonly CultureInfo DisplayCulture = CultureInfo.GetCultureInfo("en-US");
        internal static readonly int[] StandardPageSizes = { 10, 25, 50 };

        internal RentalPage(int number, int size, long total)
        {
            Number = number;
            Size = size;
            Total = total;
        }

        internal int Number { get; }
        internal int Size { get; }
        internal long Total { get; }
        internal int Last => (int)Math.Min(int.MaxValue, Total == 0 ? 1 : 1 + (Total - 1) / Size);
        internal bool HasPrevious => Number > 1;
        internal bool HasNext => Number < Last;

        internal string Range(string noun)
        {
            long start = (long)(Number - 1) * Size;
            return string.Format(DisplayCulture, "Showing {0:N0}\u2013{1:N0} of {2:N0} {3}",
                start + 1, Math.Min(start + Size, Total), Total, noun);
        }

        internal string RangeSummary()
        {
            if (Total == 0)
            {
                return "Showing 0 of 0";
            }

            long start = (long)(Number - 1) * Size;
            return string.Format(DisplayCulture, "Showing {0:N0}\u2013{1:N0} of {2:N0}",
                start + 1, Math.Min(start + Size, Total), Total);
        }

        internal static int ReadNumber(string value)
        {
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out var page) && page > 0 ? page : 1;
        }

        internal static int ReadPageSize(string value)
        {
            switch (value)
            {
                case "10": return 10;
                case "50": return 50;
                default: return 25;
            }
        }

        internal static int ReadQueueSize(string value)
        {
            switch (value)
            {
                case "25": return 25;
                case "50": return 50;
                default: return 15;
            }
        }

        internal static string Url(string path, int page, int size = 0)
        {
            return string.Format(CultureInfo.InvariantCulture,
                size == 0 ? "~/{0}?page={1}" : "~/{0}?page={1}&pageSize={2}", path, page, size);
        }

        internal static List<int?> GetPageTokens(int current, int last)
        {
            var tokens = new List<int?>();
            if (last <= 0)
            {
                return tokens;
            }

            if (last <= 7)
            {
                for (int page = 1; page <= last; page++)
                {
                    tokens.Add(page);
                }

                return tokens;
            }

            int start = Math.Max(2, current - 1);
            int end = Math.Min(last - 1, current + 1);

            if (current <= 2)
            {
                start = 2;
                end = 3;
            }
            else if (current >= last - 1)
            {
                start = last - 2;
                end = last - 1;
            }

            tokens.Add(1);
            if (start > 2)
            {
                if (start == 3)
                {
                    tokens.Add(2);
                }
                else
                {
                    tokens.Add(null);
                }
            }

            for (int page = start; page <= end; page++)
            {
                tokens.Add(page);
            }

            if (end < last - 1)
            {
                if (end == last - 2)
                {
                    tokens.Add(last - 1);
                }
                else
                {
                    tokens.Add(null);
                }
            }

            tokens.Add(last);
            return tokens;
        }
    }

    public sealed class RentalPageNumbers : WebControl, IPostBackEventHandler
    {
        private static readonly CultureInfo DisplayCulture = CultureInfo.GetCultureInfo("en-US");

        internal RentalPage Window { get; set; }
        internal Func<int, string> PageUrl { get; set; }
        public bool HasPages => Window != null && Window.Total > 0;
        public bool ShowEdges { get; set; }
        public event Action<int> PageRequested;

        protected override void Render(HtmlTextWriter writer)
        {
            if (Window == null || Window.Total == 0)
            {
                return;
            }

            if (ShowEdges)
                RenderLink(writer, "Previous", Window.HasPrevious ? Window.Number - 1 : (int?)null);

            writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-numbers");
            writer.RenderBeginTag(HtmlTextWriterTag.Span);
            foreach (var token in RentalPage.GetPageTokens(Window.Number, Window.Last))
            {
                if (!token.HasValue)
                {
                    RenderEllipsis(writer);
                    continue;
                }

                int page = token.Value;
                var text = page.ToString("N0", DisplayCulture);
                if (page == Window.Number)
                {
                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-active");
                    writer.AddAttribute("aria-current", "page");
                    writer.RenderBeginTag(HtmlTextWriterTag.Span);
                    writer.WriteEncodedText(text);
                    writer.RenderEndTag();
                }
                else
                {
                    RenderLink(writer, text, page, "Page " + text);
                }
            }
            writer.RenderEndTag();

            writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-compact");
            writer.RenderBeginTag(HtmlTextWriterTag.Span);
            writer.WriteEncodedText(string.Format(DisplayCulture, "Page {0:N0} of {1:N0}", Window.Number, Window.Last));
            writer.RenderEndTag();

            if (ShowEdges)
                RenderLink(writer, "Next", Window.HasNext ? Window.Number + 1 : (int?)null);
        }

        private void RenderLink(HtmlTextWriter writer, string text, int? page, string label = null)
        {
            writer.AddAttribute(HtmlTextWriterAttribute.Class, "btn btn-sm btn-outline-secondary");
            if (label != null)
                writer.AddAttribute("aria-label", label);
            if (page.HasValue)
            {
                string url = PageUrl == null
                    ? Page.ClientScript.GetPostBackClientHyperlink(this, page.Value.ToString(CultureInfo.InvariantCulture), true)
                    : ResolveClientUrl(PageUrl(page.Value));
                writer.AddAttribute(HtmlTextWriterAttribute.Href, url);
            }
            else
            {
                writer.AddAttribute("aria-disabled", "true");
            }

            writer.RenderBeginTag(page.HasValue ? HtmlTextWriterTag.A : HtmlTextWriterTag.Span);
            writer.WriteEncodedText(text);
            writer.RenderEndTag();
        }

        internal static void RenderEllipsis(HtmlTextWriter writer)
        {
            writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-ellipsis");
            writer.AddAttribute("aria-hidden", "true");
            writer.RenderBeginTag(HtmlTextWriterTag.Span);
            writer.WriteEncodedText("\u2026");
            writer.RenderEndTag();
        }

        void IPostBackEventHandler.RaisePostBackEvent(string eventArgument)
        {
            Page.ClientScript.ValidateEvent(UniqueID, eventArgument);
            PageRequested?.Invoke(RentalPage.ReadNumber(eventArgument));
        }
    }

    public sealed class RentalPagerBar : WebControl
    {
        private static readonly CultureInfo DisplayCulture = CultureInfo.GetCultureInfo("en-US");

        internal RentalPage Window { get; set; }
        internal Func<int, int, string> PageUrl { get; set; }
        public string AriaLabel { get; set; } = "Table pagination";
        public bool Sticky { get; set; } = true;
        public bool ShowSummary { get; set; } = true;
        public bool ShowPageSize { get; set; } = true;
        public bool ShowNavigation { get; set; } = true;
        public bool HasPages => Window != null && Window.Total > 0;

        protected override void Render(HtmlTextWriter writer)
        {
            if (Window == null || Window.Total == 0 || PageUrl == null)
            {
                return;
            }

            var footerClass = Sticky
                ? "rental-pager-footer rental-pager-bar rental-pager-sticky"
                : "rental-pager-footer rental-pager-bar";
            if (!string.IsNullOrWhiteSpace(CssClass))
            {
                footerClass += " " + CssClass.Trim();
            }
            writer.AddAttribute(HtmlTextWriterAttribute.Class, footerClass);
            writer.RenderBeginTag("footer");

            if (ShowSummary)
            {
                writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-pager-summary");
                writer.AddAttribute("role", "status");
                writer.RenderBeginTag(HtmlTextWriterTag.P);
                writer.WriteEncodedText(Window.RangeSummary());
                writer.RenderEndTag();
            }

            if (ShowPageSize || ShowNavigation)
            {
                writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-pager-controls");
                writer.RenderBeginTag(HtmlTextWriterTag.Div);

                if (ShowPageSize)
                {
                    var selectId = ClientID + "_size";
                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-size");
                    writer.RenderBeginTag(HtmlTextWriterTag.Div);

                    writer.AddAttribute(HtmlTextWriterAttribute.For, selectId);
                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "form-label");
                    writer.RenderBeginTag(HtmlTextWriterTag.Label);
                    writer.WriteEncodedText("Rows per page");
                    writer.RenderEndTag();

                    writer.AddAttribute(HtmlTextWriterAttribute.Id, selectId);
                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "form-select rental-page-size-select");
                    writer.AddAttribute("data-pager-size-select", "true");
                    writer.RenderBeginTag(HtmlTextWriterTag.Select);
                    foreach (int optionSize in RentalPage.StandardPageSizes)
                    {
                        writer.AddAttribute(HtmlTextWriterAttribute.Value, optionSize.ToString(CultureInfo.InvariantCulture));
                        writer.AddAttribute("data-url", ResolveClientUrl(PageUrl(1, optionSize)));
                        if (optionSize == Window.Size)
                        {
                            writer.AddAttribute(HtmlTextWriterAttribute.Selected, "selected");
                        }

                        writer.RenderBeginTag(HtmlTextWriterTag.Option);
                        writer.WriteEncodedText(optionSize.ToString(CultureInfo.InvariantCulture));
                        writer.RenderEndTag();
                    }
                    writer.RenderEndTag();
                    writer.RenderEndTag();
                }

                if (ShowNavigation)
                {
                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-pager");
                    writer.AddAttribute("aria-label", string.IsNullOrWhiteSpace(AriaLabel) ? "Table pagination" : AriaLabel);
                    writer.RenderBeginTag("nav");

                    RenderPageLink(writer, "Previous", Window.HasPrevious ? Window.Number - 1 : (int?)null);

                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-numbers");
                    writer.RenderBeginTag(HtmlTextWriterTag.Span);
                    foreach (var token in RentalPage.GetPageTokens(Window.Number, Window.Last))
                    {
                        if (!token.HasValue)
                        {
                            RentalPageNumbers.RenderEllipsis(writer);
                            continue;
                        }

                        int page = token.Value;
                        var text = page.ToString("N0", DisplayCulture);
                        if (page == Window.Number)
                        {
                            writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-active");
                            writer.AddAttribute("aria-current", "page");
                            writer.RenderBeginTag(HtmlTextWriterTag.Span);
                            writer.WriteEncodedText(text);
                            writer.RenderEndTag();
                        }
                        else
                        {
                            RenderPageLink(writer, text, page, "Page " + text);
                        }
                    }
                    writer.RenderEndTag();

                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-compact");
                    writer.RenderBeginTag(HtmlTextWriterTag.Span);
                    writer.WriteEncodedText(string.Format(DisplayCulture, "Page {0:N0} of {1:N0}", Window.Number, Window.Last));
                    writer.RenderEndTag();

                    RenderPageLink(writer, "Next", Window.HasNext ? Window.Number + 1 : (int?)null);

                    writer.RenderEndTag(); // nav
                }

                writer.RenderEndTag(); // .rental-pager-controls
            }
            writer.RenderEndTag(); // footer
        }

        private void RenderPageLink(HtmlTextWriter writer, string text, int? page, string label = null)
        {
            writer.AddAttribute(HtmlTextWriterAttribute.Class, "btn btn-sm btn-outline-secondary");
            if (label != null)
            {
                writer.AddAttribute("aria-label", label);
            }

            if (page.HasValue)
            {
                writer.AddAttribute(HtmlTextWriterAttribute.Href, ResolveClientUrl(PageUrl(page.Value, Window.Size)));
            }
            else
            {
                writer.AddAttribute("aria-disabled", "true");
            }

            writer.RenderBeginTag(page.HasValue ? HtmlTextWriterTag.A : HtmlTextWriterTag.Span);
            writer.WriteEncodedText(text);
            writer.RenderEndTag();
        }
    }
}
