using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Hosting;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    internal static class VehicleImages
    {
        private const string ImageFolder = "~/Content/Images/";
        private static readonly Dictionary<string, string> CategoryFiles = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            { "Mini", "mini" }, { "Economy", "economy" }, { "Compact", "compact" },
            { "Sedan", "sedan" }, { "SUV", "suv" }, { "Wagon", "wagon" }, { "Station Wagon", "wagon" },
            { "Minivan", "minivan" }, { "Cargo Van", "cargo_van" }, { "Electric Compact", "electric_compact" }
        };

        internal static string CategoryPhotoUrl(object categoryName)
        {
            var name = Convert.ToString(categoryName).Trim();
            if (!CategoryFiles.TryGetValue(name, out var file))
            {
                if (name.EndsWith(" Sedan", StringComparison.OrdinalIgnoreCase))
                    file = "sedan";
                else if (name.EndsWith(" SUV", StringComparison.OrdinalIgnoreCase))
                    file = "suv";
                else if (name.EndsWith(" Wagon", StringComparison.OrdinalIgnoreCase))
                    file = "wagon";
            }

            return file == null ? null : ImageFolder + "category_" + file + "_photo.jpeg";
        }

        internal static string FindModelPhoto(string make, string model, int year)
        {
            if (string.IsNullOrWhiteSpace(make) || string.IsNullOrWhiteSpace(model))
                return null;

            string slug = Regex.Replace(RemoveDiacritics(make + " " + model).ToLowerInvariant(), "[^a-z0-9]+", "_").Trim('_');
            if (slug.Length == 0)
                return null;

            if (year > 0)
            {
                string yearlyPhoto = ImageFolder + slug + "_" + year.ToString(CultureInfo.InvariantCulture) + ".jpeg";
                if (HostingEnvironment.VirtualPathProvider.FileExists(yearlyPhoto))
                    return yearlyPhoto;
            }

            string modelPhoto = ImageFolder + slug + ".jpeg";
            return HostingEnvironment.VirtualPathProvider.FileExists(modelPhoto) ? modelPhoto : null;
        }

        private static string RemoveDiacritics(string text)
        {
            string decomposed = text.Normalize(NormalizationForm.FormD);
            var builder = new StringBuilder(decomposed.Length);
            foreach (char ch in decomposed)
            {
                if (CharUnicodeInfo.GetUnicodeCategory(ch) != UnicodeCategory.NonSpacingMark)
                {
                    builder.Append(ch);
                }
            }

            return builder.ToString().Normalize(NormalizationForm.FormC);
        }
    }

    public sealed class VehiclePhoto : WebControl
    {
        public string Make { get; set; }
        public string Model { get; set; }
        public string Category { get; set; }
        public int ModelYear { get; set; }

        protected override void Render(HtmlTextWriter writer)
        {
            string actualPhoto = VehicleImages.FindModelPhoto(Make, Model, ModelYear);
            string image = actualPhoto ?? VehicleImages.CategoryPhotoUrl(Category) ?? "~/Content/Images/login_page_background.jpeg";
            writer.AddAttribute(HtmlTextWriterAttribute.Class, string.IsNullOrEmpty(CssClass) ? "vehicle-photo" : "vehicle-photo " + CssClass);
            writer.RenderBeginTag(HtmlTextWriterTag.Div);
            writer.AddAttribute(HtmlTextWriterAttribute.Src, ResolveClientUrl(image));
            writer.AddAttribute(HtmlTextWriterAttribute.Alt, string.Empty);
            writer.AddAttribute("loading", "lazy");
            writer.AddAttribute("decoding", "async");
            writer.RenderBeginTag(HtmlTextWriterTag.Img);
            writer.RenderEndTag();
            if (actualPhoto == null)
            {
                writer.AddAttribute(HtmlTextWriterAttribute.Class, "vehicle-photo-badge");
                writer.RenderBeginTag(HtmlTextWriterTag.Span);
                writer.WriteEncodedText("Representative image");
                writer.RenderEndTag();
            }

            writer.RenderEndTag();
        }
    }
}
