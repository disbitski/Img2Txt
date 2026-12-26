# Img2Txt

**Right-click any image. Copy all its text. Paste it anywhere.**

macOS lets you grab the text out of a screenshot. Img2Txt puts that one click away in Windows 11 File Explorer, and tidies up the right-click menu while it's there.

<p align="center">
  <img src="docs/context-menu.png" width="420" alt="The simplified right-click menu with Img2Txt - Copy All Text highlighted">
</p>

## What you get

- **One-click text copy.** Choose **Img2Txt - Copy All Text**, see "Text Copied", and paste.
- **Real sentences, not chopped-up lines.** Wrapped lines are rejoined into paragraphs. Headings, lists, columns and code keep their line breaks.
- **Private and offline.** It uses the text recognition built into Windows. Your images never leave your PC.
- **A cleaner right-click menu.** No more "Show more options", and far less clutter.
- **Tiny.** One 19 KB program that runs only when you click it. No administrator rights needed.

## Install

1. Download this repository (**Code > Download ZIP**) and extract it.
2. Double-click **`Install.cmd`**.
3. Press **Y** when it offers to restart File Explorer.

To keep your current right-click menu and add only the Img2Txt entry, run this in the extracted folder instead:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -KeepMenu
```

With `-KeepMenu`, Windows 11 puts Img2Txt under **Show more options** (or **Shift + right-click**).

## Uninstall

Double-click **`Uninstall.cmd`**. It removes Img2Txt and restores the original menu.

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

Works with PNG, JPG, BMP, GIF, TIFF and WebP, plus HEIC and AVIF if Windows has the codecs installed. PNG and JPG are the ones that have been tested.

Ordinary text reads well, including dark mode, rotated photos and transparent images. Windows' text recognition is weaker on symbols, numbers and very small print, so double-check figures and code. It reads the languages you have installed in Windows.

## How it works

| File | Purpose |
| --- | --- |
| [`Img2Txt.cs`](Img2Txt.cs) | Loads the image, runs `Windows.Media.Ocr`, fills the clipboard, shows the message |
| [`Reflow.cs`](Reflow.cs) | Uses each line's position to tell wrapped sentences from real line breaks |
| [`install.ps1`](install.ps1) | Installs or removes the program and its menu entry |
| [`simplify-menu.ps1`](simplify-menu.ps1) | Switches to the full menu and hides the clutter; `-Undo` reverses it |
| [`build.ps1`](build.ps1) | Rebuilds `Img2Txt.exe` with the C# compiler included in Windows (needs the Windows SDK) |

Built with [Claude Code](https://claude.com/claude-code).
