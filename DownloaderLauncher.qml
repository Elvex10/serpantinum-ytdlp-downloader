import QtQuick
import qs.sdk
import "UrlHelpers.js" as Helpers

LauncherProvider {
    id: root

    function query(text) {
        var mainObj = plugin ? plugin.main : null;
        if (!mainObj) return [];

        var items = [];
        var trimmed = String(text || "").trim();
        var manual = Helpers.parseManualUrl(trimmed);
        var urlObj = manual || (mainObj.hasDetectedLink ? {
            url: mainObj.detectedUrl,
            site: mainObj.detectedSite,
            siteLabel: mainObj.detectedSiteLabel,
            icon: mainObj.detectedIcon
        } : null);

        var qLabel = mainObj.videoQuality === "best"
            ? plugin.t("settings.qualityBest", "Best")
            : (mainObj.videoQuality + "p");
        var aLabel = Helpers.audioFormatLabel(mainObj.audioFormat);

        if (mainObj.isDownloading) {
            var statusSub = mainObj.isPostProcessing
                ? plugin.t("status.converting", "Converting / merging...")
                : (Math.round(mainObj.progress) + "%" + (mainObj.speed ? (" · " + mainObj.speed) : ""));
            items.push({
                id: "cancel_active",
                title: plugin.t("launcher.cancelActive", "Cancel active download") + ": " + mainObj.activeTitle,
                subtitle: statusSub,
                icon: "󰅖",
                action: "cancel"
            });
        }

        if (urlObj) {
            var srcLabel = manual
                ? urlObj.siteLabel
                : (urlObj.siteLabel + " · " + plugin.t("popup.clipboardLink", "Clipboard link"));
            items.push({
                id: "dl_video_" + urlObj.url,
                title: plugin.t("action.downloadVideo", "Download video") + " (MP4 · " + qLabel + ")",
                subtitle: srcLabel + " — " + Helpers.shortUrl(urlObj.url, 56),
                icon: "󰕧",
                action: "video",
                url: urlObj.url
            });
            items.push({
                id: "dl_audio_" + urlObj.url,
                title: plugin.t("action.downloadAudio", "Download audio") + " (" + aLabel + ")",
                subtitle: srcLabel + " — " + Helpers.shortUrl(urlObj.url, 56),
                icon: "󰎈",
                action: "audio",
                url: urlObj.url
            });
        }

        // Open folder shortcut
        items.push({
            id: "open_downloads",
            title: plugin.t("action.openFolder", "Open downloads folder"),
            subtitle: mainObj.downloadDirRaw,
            icon: "󰉋",
            action: "open_dir"
        });

        // Recent downloaded files (filtered if user typed a search term instead of URL)
        var filterTerm = manual ? "" : trimmed.toLowerCase();
        var hist = mainObj.history || [];
        for (var i = 0; i < hist.length; i++) {
            var h = hist[i];
            var hTitle = String(h.title || h.filename || "");
            if (filterTerm !== "" && hTitle.toLowerCase().indexOf(filterTerm) < 0) continue;
            items.push({
                id: "hist_" + h.id,
                title: hTitle,
                subtitle: (h.formatLabel || "MP4") + " · " + Helpers.siteMeta(h.site).label + " — " + plugin.t("launcher.openFile", "Open file"),
                icon: h.mode === "audio" ? "󰎈" : "󰕧",
                action: "open_file",
                filepath: h.filepath,
                dir: h.dir
            });
        }

        return items;
    }

    function activate(item) {
        var mainObj = plugin ? plugin.main : null;
        if (!mainObj || !item) return true;

        if (item.action === "video") {
            mainObj.enqueueDownload(item.url, "video");
        } else if (item.action === "audio") {
            mainObj.enqueueDownload(item.url, "audio");
        } else if (item.action === "cancel") {
            mainObj.cancelDownload();
        } else if (item.action === "open_dir") {
            mainObj.openDownloadDir();
        } else if (item.action === "open_file") {
            mainObj.openFile(item.filepath, item.dir);
        }
        return true;
    }
}
