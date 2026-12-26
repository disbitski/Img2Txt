// Img2Txt - copies all text found in an image to the clipboard.
// Uses the OCR engine built into Windows; nothing leaves the PC.
//
//   Img2Txt.exe <image>                 OCR to clipboard, show "Text Copied"
//   Img2Txt.exe <image> --out <file>    OCR to a UTF-8 file, no UI (for testing)

using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Threading.Tasks;
using System.Windows.Forms;
using Windows.Graphics.Imaging;
using Windows.Media.Ocr;

static class Program
{
    [DllImport("user32.dll")]
    static extern bool SetProcessDPIAware();

    [STAThread]
    static int Main(string[] args)
    {
        SetProcessDPIAware();
        Application.EnableVisualStyles();

        string outFile = args.Length == 3 && args[1] == "--out" ? args[2] : null;
        if (args.Length != 1 && outFile == null)
        {
            Popup.Show("Right-click an image and choose Img2Txt", false);
            return 2;
        }

        try
        {
            // Run on the thread pool so blocking here cannot deadlock the UI thread.
            string text = Task.Run(() => Ocr.ReadAsync(args[0])).GetAwaiter().GetResult();

            if (outFile != null)
            {
                File.WriteAllText(outFile, text);
                return 0;
            }
            if (text.Length == 0)
            {
                // Leave whatever is already on the clipboard alone.
                Popup.Show("No text found", false);
                return 1;
            }

            // Retry: another program may briefly hold the clipboard open.
            Clipboard.SetDataObject(text, true, 20, 100);
            Popup.Show("Text Copied", true);
            return 0;
        }
        catch (Exception ex)
        {
            if (outFile != null) File.WriteAllText(outFile, "ERROR: " + ex);
            else MessageBox.Show("Could not copy text from this image.\n\n" +
                // WINCODEC_ERR_COMPONENTNOTFOUND: no decoder recognises the file.
                (ex.HResult == unchecked((int)0x88982F50)
                    ? "The file is damaged, or Windows has no codec installed for this format."
                    : ex.Message),
                "Img2Txt", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 3;
        }
    }
}

static class Ocr
{
    // Enlarging screen-sized text helps recognition; big images don't need it.
    const double UpscaleFactor = 2;
    const double UpscaleMaxPixels = 9000000;

    public static async Task<string> ReadAsync(string path)
    {
        OcrEngine engine = OcrEngine.TryCreateFromUserProfileLanguages();
        if (engine == null && OcrEngine.AvailableRecognizerLanguages.Count > 0)
            engine = OcrEngine.TryCreateFromLanguage(OcrEngine.AvailableRecognizerLanguages[0]);
        if (engine == null)
            throw new InvalidOperationException(
                "No Windows OCR language is installed. Add one in Settings > Time & language > Language & region.");

        using (FileStream file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
        {
            BitmapDecoder decoder = await BitmapDecoder.CreateAsync(file.AsRandomAccessStream());

            // Scanned TIFFs can have several pages. Other formats: first frame only.
            uint frames = decoder.DecoderInformation.CodecId == BitmapDecoder.TiffDecoderId ? decoder.FrameCount : 1;
            List<string> pages = new List<string>();
            for (uint i = 0; i < frames; i++)
            {
                string page = await ReadFrameAsync(engine, await decoder.GetFrameAsync(i));
                if (page.Length > 0) pages.Add(page);
            }
            return string.Join(Environment.NewLine + Environment.NewLine, pages);
        }
    }

    static async Task<string> ReadFrameAsync(OcrEngine engine, BitmapFrame frame)
    {
        double w = frame.PixelWidth, h = frame.PixelHeight;
        double scale = w * h * UpscaleFactor * UpscaleFactor <= UpscaleMaxPixels * 4 ? UpscaleFactor : 1;
        scale = Math.Min(scale, OcrEngine.MaxImageDimension / Math.Max(w, h));

        BitmapTransform transform = new BitmapTransform();
        transform.InterpolationMode = BitmapInterpolationMode.Cubic;
        transform.ScaledWidth = (uint)Math.Max(1, Math.Floor(w * scale));
        transform.ScaledHeight = (uint)Math.Max(1, Math.Floor(h * scale));

        PixelDataProvider provider = await frame.GetPixelDataAsync(
            BitmapPixelFormat.Bgra8, BitmapAlphaMode.Straight, transform,
            ExifOrientationMode.RespectExifOrientation, ColorManagementMode.DoNotColorManage);
        byte[] pixels = provider.DetachPixelData();

        // EXIF rotation by 90 degrees swaps the output dimensions.
        bool swapped = frame.OrientedPixelWidth != frame.PixelWidth;
        int outW = (int)(swapped ? transform.ScaledHeight : transform.ScaledWidth);
        int outH = (int)(swapped ? transform.ScaledWidth : transform.ScaledHeight);

        // Transparent images: try a white backdrop, then black for light-coloured text.
        bool transparent = false;
        for (int i = 3; i < pixels.Length && !transparent; i += 4) transparent = pixels[i] != 255;

        string text = await RecognizeAsync(engine, transparent ? Flatten(pixels, 255) : pixels, outW, outH);
        if (text.Length == 0 && transparent)
            text = await RecognizeAsync(engine, Flatten(pixels, 0), outW, outH);
        return text;
    }

    static byte[] Flatten(byte[] src, int backdrop)
    {
        byte[] dst = new byte[src.Length];
        for (int i = 0; i < src.Length; i += 4)
        {
            int a = src[i + 3];
            for (int c = 0; c < 3; c++)
                dst[i + c] = (byte)((src[i + c] * a + backdrop * (255 - a)) / 255);
            dst[i + 3] = 255;
        }
        return dst;
    }

    static async Task<string> RecognizeAsync(OcrEngine engine, byte[] pixels, int width, int height)
    {
        using (SoftwareBitmap bitmap = SoftwareBitmap.CreateCopyFromBuffer(
            pixels.AsBuffer(), BitmapPixelFormat.Bgra8, width, height, BitmapAlphaMode.Premultiplied))
        {
            OcrResult result = await engine.RecognizeAsync(bitmap);
            return Reflow.Join(result.Lines);
        }
    }
}

// Small message beside the mouse that closes itself and never takes focus.
class Popup : Form
{
    Popup(string message, bool success)
    {
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.Manual;
        ShowInTaskbar = false;
        TopMost = true;
        BackColor = success ? Color.FromArgb(16, 110, 60) : Color.FromArgb(60, 60, 60);

        Label label = new Label();
        label.Text = message;
        label.Font = new Font("Segoe UI Semibold", 12f);
        label.ForeColor = Color.White;
        label.AutoSize = true;
        label.Padding = new Padding(18, 12, 18, 12);
        label.Click += delegate { Close(); };
        Controls.Add(label);
        ClientSize = label.PreferredSize;

        Point p = Cursor.Position;
        Rectangle area = Screen.FromPoint(p).WorkingArea;
        Location = new Point(
            Math.Max(area.Left, Math.Min(p.X + 12, area.Right - Width)),
            Math.Max(area.Top, Math.Min(p.Y + 12, area.Bottom - Height)));

        Timer timer = new Timer();
        timer.Interval = 1800;
        timer.Tick += delegate { Close(); };
        timer.Start();
    }

    protected override bool ShowWithoutActivation { get { return true; } }

    public static void Show(string message, bool success)
    {
        Application.Run(new Popup(message, success));
    }
}
