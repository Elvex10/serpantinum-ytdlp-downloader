# Media downloader (yt-dlp)

One-click media downloader for Serpantinum powered by `yt-dlp`.

Watches your Wayland clipboard for YouTube, TikTok, X (Twitter), Twitch, and Instagram links without polling (`wl-paste --watch`), lets you start **Video (MP4)** or **Audio (MP3 / Opus / M4A)** downloads from the bar popup or the launcher, shows a compact live progress bar in the top bar, and saves finished files to `~/Downloads` with one-click **Open folder** / **Open file** actions.

## Features

- **Automatic clipboard detection:** Instantly recognises links from YouTube (`youtube.com`, `youtu.be`, `music.youtube.com`, Shorts), TikTok, X / Twitter, Twitch, and Instagram.
- **One-click popup:** Choose **Video (MP4)** or **Audio (MP3 / Opus / M4A)**, or paste any other `yt-dlp`-compatible URL manually.
- **Compact bar progress:** Displays a slim progress bar and percentage while downloading, switches to a checkmark when complete, and right-clicking opens your downloads folder.
- **Download queue & history:** Queue multiple links, cancel active downloads cleanly, and open finished files or folders from the recent list.
- **Launcher integration:** Dedicated **Media downloader** tab in the launcher plus the `dl ` prefix to grab clipboard or typed links straight from the keyboard.
- **IPC actions:** `downloadVideo`, `downloadAudio`, `cancel`, `openFolder`, and `status`.

## Requirements

- `yt-dlp` (required for downloading)
- `ffmpeg` (recommended for merging high-resolution MP4 streams and required for MP3/Opus/M4A audio extraction)
- `wl-clipboard` (`wl-paste`, recommended for instant event-driven clipboard watching)

## Permissions

- `exec` — runs `yt-dlp` (via `ytdlp_runner.py`) and `wl-paste --watch` (via `clip_watch.py`).
- `clipboard` — reads the latest clipboard entry as a fallback when opening the popup.

## Settings

| Setting | Description | Default |
| --- | --- | --- |
| Download folder | Destination folder for downloaded files (supports `~`) | `~/Downloads` |
| Video quality | Maximum MP4 resolution (`Best`, `1080p`, `720p`, `480p`) | `1080p` |
| Audio format | Output audio format (`MP3`, `Opus`, `M4A`) | `MP3` |
| Watch clipboard automatically | Monitor clipboard changes in the background | `true` |
| Notify on finish | Send a desktop notification when a download finishes or fails | `true` |
| Hide bar icon when idle | Hide the bar module unless a link is detected or downloading | `false` |

## License

MIT
