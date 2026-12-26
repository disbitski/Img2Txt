# Img2Txt

**Right-click an image in Windows 11 File Explorer. Copy the text. Paste it anywhere.**

I missed the old Windows right-click menu. When Windows 11 changed it, I found myself clicking **Show more options** almost every time. And when I got there, the full menu was bloated with commands I rarely used.

I wanted the basics back in plain sight: **Copy, Paste, Rename, Delete, and Properties**, with room for tools I actually use, like **7-Zip**. That's what the default Img2Txt install gives me. It brings back the classic menu and trims the clutter. The commands you see depend on what you right-click, what's on your clipboard, and which apps you have installed.

For screenshots, I added one more command: **Img2Txt - Copy All Text**. It uses the OCR built into Windows to read the image offline, then joins wrapped lines so I can paste a paragraph without fixing every line break.

<p align="center">
  <img src="docs/context-menu.png" width="420" alt="The simplified right-click menu with Img2Txt - Copy All Text highlighted">
</p>

## What you get

- **Copy from File Explorer.** Choose **Img2Txt - Copy All Text**. When you see **Text Copied**, paste wherever you're working. If Windows finds no text, Img2Txt leaves your clipboard alone.
- **Fewer broken lines.** Img2Txt uses spacing and word positions to tell wrapped text from headings, lists, columns and code. It can also correct some punctuation in paragraphs, so check the result when exact wording matters.
- **Local recognition.** Img2Txt doesn't upload your images or require a cloud account.
- **Small and on demand.** The 19 KB program runs only when you use it. No administrator rights needed.

## Install

Download this repository (**Code > Download ZIP**) and extract it. The included app is built for **Windows 11 x64** and needs at least one Windows OCR language installed.

**To simplify the menu too**, double-click **`Install.cmd`**. This switches to the full right-click menu and [hides several commands](#what-the-menu-cleanup-changes) across your Windows account, including on other files and folders. Let any file transfers finish before pressing **Y** to restart File Explorer. This closes open Explorer windows.

**To keep your current menu** and add only the Img2Txt entry, run this in the extracted folder instead:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -KeepMenu
```

With `-KeepMenu`, Windows 11 puts Img2Txt under **Show more options** (or **Shift + right-click**).

## Uninstall

Double-click **`Uninstall.cmd`** to remove Img2Txt and undo its menu changes. If you enabled menu cleanup, choose **Y** to restart File Explorer and see the changes.

## What the menu cleanup changes

Everything is a per-user setting. Nothing is uninstalled, and Microsoft Defender keeps protecting your PC; only its menu shortcut is hidden.

| Hidden entry | Where |
| --- | --- |
| Edit with Paint, Print, Rotate left / right, Cast to Device | Images |
| Add to Favorites, Edit in Notepad, Scan with Microsoft Defender, XnShell, Give access to, Share | All files |
| Copy as path, Send to, Restore previous versions | All files and folders |

Good to know:

- Hiding **Edit in Notepad** also makes Windows drop **Open in Terminal**, and possibly other app entries, from the folder menu.
- The **Previous Versions** tab in Properties may disappear too.
- **Create shortcut** is built into Windows and stays.
- The full menu relies on an unofficial Windows setting. A future update could bring the short menu back, in which case Img2Txt moves to **Show more options**.

To choose what gets hidden, edit the lists at the top of [`simplify-menu.ps1`](simplify-menu.ps1). Run `Uninstall.cmd` before editing and `Install.cmd` after.

## Formats and accuracy

Img2Txt adds a menu entry for PNG, JPG, JPEG, JFIF, BMP, GIF, TIFF, TIF, WebP, HEIC and AVIF. Windows needs a compatible decoder for the format. PNG and JPG are the ones that have been tested.

Select one file at a time. For a multipage TIFF, Img2Txt reads every page. For an animated GIF or other multi-frame format, it reads only the first frame.

Ordinary text reads well, including dark mode, rotated photos and transparent images. Windows' text recognition is weaker on symbols, numbers and very small print, so double-check figures and code. Img2Txt uses the Windows OCR languages installed on your PC. If none are available, add one in **Settings > Time & language > Language & region**.

## How it works

| File | Purpose |
| --- | --- |
| [`Img2Txt.cs`](Img2Txt.cs) | Loads the image, runs `Windows.Media.Ocr`, fills the clipboard, shows the message |
| [`Reflow.cs`](Reflow.cs) | Uses each line's position to tell wrapped sentences from real line breaks |
| [`install.ps1`](install.ps1) | Installs or removes the program and its menu entry |
| [`simplify-menu.ps1`](simplify-menu.ps1) | Switches to the full menu and hides the clutter; `-Undo` reverses it |
| [`build.ps1`](build.ps1) | Rebuilds `Img2Txt.exe` with the C# compiler included in Windows (needs the Windows SDK) |

## License

Img2Txt original project code is available under the [MIT License](LICENSE).
Copyright (c) 2026 Dave Isbitski.

Third-party components retain their own licenses and notices. The MIT license
does not cover third-party artwork, content, names, logos, or trademarks shown
in screenshots or referenced by the app, including Microsoft Windows content.
Those remain with their respective owners; this repository does not grant
permission to reuse them.
