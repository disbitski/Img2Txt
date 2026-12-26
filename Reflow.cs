// Rejoins lines that were only wrapped to fit the width of the image.
//
// OCR reports one line per row of pixels. A row is treated as wrapped when the first word
// of the next row would not have fitted in the space left at its end, or when the sentence
// plainly carries on (next row starts in lower case). Real breaks are kept: paragraph gaps,
// short last lines, headings, list items, separate columns and code.

using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using Windows.Media.Ocr;

class TextLine
{
    public string Text;
    public double Left, Right, Top, Bottom, FirstWordWidth;

    public double Height { get { return Bottom - Top; } }
    public double Middle { get { return (Top + Bottom) / 2; } }
    public double Center { get { return (Left + Right) / 2; } }

    public static TextLine From(OcrLine line)
    {
        TextLine t = new TextLine();
        t.Text = line.Text.Trim();
        t.Left = line.Words.Min(w => w.BoundingRect.Left);
        t.Right = line.Words.Max(w => w.BoundingRect.Right);
        t.Top = line.Words.Min(w => w.BoundingRect.Top);
        t.Bottom = line.Words.Max(w => w.BoundingRect.Bottom);
        t.FirstWordWidth = line.Words[0].BoundingRect.Width;
        return t;
    }
}

static class Reflow
{
    // "- item", "* item", "1. item", "2) item", "a) item"
    static readonly Regex ListItem = new Regex(@"^([-*+\u2022\u25CF\u25E6\u25AA\u00B7\u2013\u2014]\s|(\d{1,3}|[A-Za-z])[.)]\s)");
    static readonly Regex SentenceEnd = new Regex("[.!?:][\"'\u201D\u2019)\\]]*$");
    static readonly Regex CodeEnd = new Regex(@"[;{}]$");

    const int MinWrappedChars = 25;  // shorter rows are labels or menu items unless in a block of prose
    const int LongLineChars = 40;

    public static string Join(IEnumerable<OcrLine> ocrLines)
    {
        List<TextLine> lines = MergeRows(ocrLines.Where(l => l.Words.Count > 0).Select(TextLine.From));
        StringBuilder output = new StringBuilder();
        double pitch = TypicalPitch(lines);

        for (int start = 0; start < lines.Count; )
        {
            int end = start + 1;
            while (end < lines.Count && SameBlock(lines[end - 1], lines[end], pitch)) end++;

            if (output.Length > 0) output.Append(Environment.NewLine);
            AppendBlock(output, lines.GetRange(start, end - start));
            start = end;
        }
        return output.ToString();
    }

    // OCR sometimes splits one row into pieces, and can return them out of order.
    // Pieces separated by a wide gap are left alone: those are columns.
    static List<TextLine> MergeRows(IEnumerable<TextLine> pieces)
    {
        List<TextLine> rows = new List<TextLine>();
        foreach (TextLine piece in pieces)
        {
            TextLine row = rows.LastOrDefault();
            if (row != null)
            {
                double height = Math.Max(row.Height, piece.Height);
                double gap = Math.Max(piece.Left - row.Right, row.Left - piece.Right);
                if (Math.Abs(row.Middle - piece.Middle) < height * 0.5 && gap >= 0 && gap < height * 1.2)
                {
                    bool after = piece.Left > row.Left;
                    row.Text = after ? row.Text + " " + piece.Text : piece.Text + " " + row.Text;
                    if (!after) row.FirstWordWidth = piece.FirstWordWidth;
                    row.Left = Math.Min(row.Left, piece.Left);
                    row.Right = Math.Max(row.Right, piece.Right);
                    row.Top = Math.Min(row.Top, piece.Top);
                    row.Bottom = Math.Max(row.Bottom, piece.Bottom);
                    continue;
                }
            }
            rows.Add(piece);
        }
        return rows;
    }

    // Fixes two common OCR misreads, only in text already known to be wrapped prose:
    // a comma read as a slash ("ends/ so"), and a final period read as a comma.
    static string FixPunctuation(string paragraph)
    {
        paragraph = Regex.Replace(paragraph, @"(?<=[A-Za-z]{2})/(?= [A-Za-z])", ",");
        return Regex.Replace(paragraph, @"(?<=[a-z]{2}),$", ".");
    }

    // Normal distance between two rows of the same paragraph.
    static double TypicalPitch(List<TextLine> lines)
    {
        List<double> steps = new List<double>();
        for (int i = 1; i < lines.Count; i++)
        {
            double step = lines[i].Middle - lines[i - 1].Middle;
            double height = Math.Max(lines[i].Height, lines[i - 1].Height);
            if (step > height * 0.6 && step < height * 2.6) steps.Add(step);
        }
        if (steps.Count == 0) return double.MaxValue;
        steps.Sort();
        // Lower third, so pages with many short paragraphs still give the within-paragraph step.
        return steps[steps.Count / 3];
    }

    // Consecutive rows with normal spacing, similar text size, in the same column.
    static bool SameBlock(TextLine a, TextLine b, double pitch)
    {
        double height = Math.Max(a.Height, b.Height);
        double step = b.Middle - a.Middle;
        if (step < height * 0.6 || step > height * 2.6 || step > pitch * 1.3) return false;
        if (height > Math.Min(a.Height, b.Height) * 1.45) return false;
        return Math.Min(a.Right, b.Right) > Math.Max(a.Left, b.Left);
    }

    static void AppendBlock(StringBuilder output, List<TextLine> block)
    {
        double left = block.Min(l => l.Left), right = block.Max(l => l.Right);
        int steps = block.Count - 1;
        int full = 0;
        for (int i = 0; i < steps; i++) if (IsFull(block[i], block[i + 1], right)) full++;

        bool prose = steps >= 2 && full >= steps * 0.6
            && block.Average(l => l.Text.Length) >= MinWrappedChars;

        TextLine first = block[0]; // first row of the current paragraph
        string paragraph = first.Text;
        bool wrapped = false;
        for (int i = 1; i < block.Count; i++)
        {
            TextLine prev = block[i - 1], next = block[i];
            if (IsWrapped(prev, next, first, left, right, prose))
            {
                // Keep a trailing hyphen: "well-" + "known" must not become "wellknown".
                if (!Regex.IsMatch(prev.Text, @"\w-$")) paragraph += " ";
                paragraph += next.Text;
                wrapped = true;
            }
            else
            {
                output.Append(wrapped ? FixPunctuation(paragraph) : paragraph).Append(Environment.NewLine);
                first = next;
                paragraph = next.Text;
                wrapped = false;
            }
        }
        output.Append(wrapped ? FixPunctuation(paragraph) : paragraph);
    }

    // True when the next row's first word would not have fitted at the end of this row.
    static bool IsFull(TextLine line, TextLine next, double right)
    {
        return right - line.Right < next.FirstWordWidth + line.Height * 0.4;
    }

    static bool IsWrapped(TextLine prev, TextLine next, TextLine first, double left, double right, bool prose)
    {
        if (ListItem.IsMatch(next.Text) || CodeEnd.IsMatch(prev.Text) || CodeEnd.IsMatch(next.Text)) return false;

        // An indented row starts a new paragraph, except under a list item or in centred text.
        bool centred = Math.Abs(prev.Center - next.Center) < prev.Height;
        if (next.Left - prev.Left > prev.Height * 0.8 && !centred && !ListItem.IsMatch(first.Text)) return false;

        bool full = IsFull(prev, next, right);
        bool sentenceEnded = SentenceEnd.IsMatch(prev.Text);
        bool continues = !sentenceEnded && (char.IsLower(next.Text[0]) || prev.Text.EndsWith(","));

        if (full && prose) return true;
        if (continues && prev.Text.Length >= MinWrappedChars && prev.Right - left > (right - left) * 0.6) return true;
        // Two-row paragraphs give little evidence, so also require it to read like a sentence.
        return full && prev.Text.Length >= LongLineChars && SentenceEnd.IsMatch(next.Text);
    }
}
