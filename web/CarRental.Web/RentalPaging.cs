using System;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    internal sealed class RentalPage
    {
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
            return string.Format(CultureInfo.CurrentCulture, "Showing {0:N0}\u2013{1:N0} of {2:N0} {3}",
                start + 1, Math.Min(start + Size, Total), Total, noun);
        }

        internal static int ReadNumber(string value)
        {
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out var page) && page > 0 ? page : 1;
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
    }

    public sealed class RentalPageNumbers : WebControl, IPostBackEventHandler
    {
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
            int first = Math.Max(1, Window.Number - 2);
            int last = (int)Math.Min(Window.Last, (long)Window.Number + 2);
            for (long page = first; page <= last; page++)
            {
                var text = page.ToString("N0", CultureInfo.CurrentCulture);
                if (page == Window.Number)
                {
                    writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-active");
                    writer.AddAttribute("aria-current", "page");
                    writer.RenderBeginTag(HtmlTextWriterTag.Span);
                    writer.WriteEncodedText(text);
                    writer.RenderEndTag();
                }
                else
                    RenderLink(writer, text, (int)page, "Page " + text);
            }
            writer.RenderEndTag();

            writer.AddAttribute(HtmlTextWriterAttribute.Class, "rental-page-compact");
            writer.RenderBeginTag(HtmlTextWriterTag.Span);
            writer.WriteEncodedText(string.Format(CultureInfo.CurrentCulture, "Page {0:N0} of {1:N0}", Window.Number, Window.Last));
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

        void IPostBackEventHandler.RaisePostBackEvent(string eventArgument)
        {
            Page.ClientScript.ValidateEvent(UniqueID, eventArgument);
            PageRequested?.Invoke(RentalPage.ReadNumber(eventArgument));
        }
    }
}
