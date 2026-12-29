import QtQuick
import Quickshell
import Quickshell.Io
import qs.sdk
import "UrlHelpers.js" as Helpers

PluginMain {
    id: root

    readonly property bool canExec: !!(plugin && plugin.permissions && plugin.permissions.has("exec"))
    readonly property bool canClipboard: !!(plugin && plugin.permissions && plugin.permissions.has("clipboard") && plugin.clipboard)

    readonly property string downloadDirRaw: plugin ? String(plugin.setting("downloadDir", "~/Downloads") || "~/Downloads").trim() : "~/Downloads"
    readonly property string downloadDir: _expandHome(downloadDirRaw !== "" ? downloadDirRaw : "~/Downloads")
    readonly property string videoQuality: {
        var q = plugin ? String(plugin.setting("videoQuality", "1080") || "1080") : "1080";
        return ["best", "1080", "720", "480"].indexOf(q) >= 0 ? q : "1080";
    }
    readonly property string audioFormat: {
        var f = plugin ? String(plugin.setting("audioFormat", "mp3") || "mp3").toLowerCase() : "mp3";
        return ["mp3", "opus", "m4a"].indexOf(f) >= 0 ? f : "mp3";
    }
    readonly property bool watchClipboard: plugin ? !!plugin.setting("watchClipboard", true) : true
    readonly property bool notifyOnComplete: plugin ? !!plugin.setting("notifyOnComplete", true) : true
    readonly property bool hideWhenIdle: plugin ? !!plugin.setting("hideWhenIdle", false) : false

    // Detected clipboard link state
    property string detectedUrl: ""
    property string detectedSite: ""
    property string detectedSiteLabel: ""
    property string detectedIcon: "󰇚"
    property string _dismissedUrl: ""
    property bool _noWlPaste: false

    // Active download state
    property bool isDownloading: false
    property bool isPostProcessing: false
    property string activeUrl: ""
    property string activeSite: ""
    property string activeMode: "video"
    property string activeTitle: ""
    property real progress: 0
    property string speed: ""
    property string eta: ""
    property string totalSize: ""

    // Queue & history
    property var queue: []
    property var history: []
    property string errorText: ""
    property bool justFinished: false
    property string lastCompletedTitle: ""
    property string lastCompletedDir: ""
    property string lastCompletedFile: ""

    property bool _unloading: false
    property bool _cancelling: false
    property bool _receivedTerminalEvent: false
    property int _nextJobId: 1
    property var _currentJob: null

    readonly property bool hasDetectedLink: detectedUrl !== ""

    function _t(key, fallback) {
        return plugin ? plugin.t(key, fallback) : fallback;
    }

    function _expandHome(p) {
        var s = String(p || "").trim();
        var home = Quickshell.env("HOME") || "";
        if (home !== "") {
            if (s === "~") return home;
            if (s.indexOf("~/") === 0) return home + s.slice(1);
        }
        return s;
    }

    function _toFileUrl(absPath) {
        var p = String(absPath || "");
        if (p === "") return "";
        if (p.indexOf("file://") === 0) return p;
        // Encode path segments safely while preserving slashes
        var encoded = p.split("/").map(function(seg) { return encodeURIComponent(seg); }).join("/");
        return "file://" + encoded;
    }

    function _applyClipboardText(text, forceShow) {
        var parsed = Helpers.extractSupportedUrl(text);
        if (!parsed) return;
        if (!forceShow && parsed.url === _dismissedUrl) return;
        if (forceShow) _dismissedUrl = "";
        detectedUrl = parsed.url;
        detectedSite = parsed.site;
        detectedSiteLabel = parsed.siteLabel;
        detectedIcon = parsed.icon;
    }

    function dismissDetectedLink() {
        _dismissedUrl = detectedUrl;
        detectedUrl = "";
        detectedSite = "";
        detectedSiteLabel = "";
        detectedIcon = "󰇚";
    }

    function clearError() {
        errorText = "";
    }

    function checkClipboardNow(forceShow) {
        if (canClipboard) {
            plugin.clipboard.list(0, 1, function(items) {
                if (_unloading) return;
                if (Array.isArray(items) && items.length > 0) {
                    var item = items[0];
                    var text = typeof item === "string"
                        ? item
                        : String(item.content || item.text || item.preview || "");
                    if (text !== "") {
                        _applyClipboardText(text, !!forceShow);
                        return;
                    }
                }
                _fallbackWlPasteOnce(!!forceShow);
            });
        } else {
            _fallbackWlPasteOnce(!!forceShow);
        }
    }

    function _fallbackWlPasteOnce(forceShow) {
        if (!canExec || _unloading) return;
        plugin.exec(["wl-paste", "--no-newline", "--type", "text/plain"], function(code, stdout) {
            if (_unloading) return;
            if (code === 0 && stdout) {
                _applyClipboardText(stdout, forceShow);
            }
        });
    }

    function enqueueDownload(rawUrl, mode) {
        if (!canExec) {
            errorText = _t("error.noExec", "Command execution permission is required.");
            return false;
        }
        var target = String(rawUrl || "").trim();
        if (target === "") target = detectedUrl;
        var parsed = Helpers.parseManualUrl(target);
        if (!parsed) {
            errorText = _t("error.invalidUrl", "Please enter or copy a valid http(s) link.");
            return false;
        }

        var m = (mode === "audio") ? "audio" : "video";
        errorText = "";

        var job = {
            id: _nextJobId++,
            url: parsed.url,
            site: parsed.site,
            siteLabel: parsed.siteLabel,
            icon: parsed.icon,
            mode: m
        };

        if (parsed.url === detectedUrl) {
            dismissDetectedLink();
        }

        if (isDownloading) {
            // Avoid duplicate identical job in queue or active
            if (activeUrl === job.url && activeMode === job.mode) return true;
            for (var i = 0; i < queue.length; i++) {
                if (queue[i].url === job.url && queue[i].mode === job.mode) return true;
            }
            queue = queue.concat([job]);
            return true;
        }

        _startJob(job);
        return true;
    }

    function removeFromQueue(jobId) {
        queue = queue.filter(function(j) { return j.id !== jobId; });
    }

    function cancelDownload() {
        if (!isDownloading || !dlProc.running) return;
        _cancelling = true;
        dlProc.signal(15);
    }

    function _startJob(job) {
        if (!plugin || !canExec || _unloading) return;
        _currentJob = job;
        _cancelling = false;
        _receivedTerminalEvent = false;
        isDownloading = true;
        isPostProcessing = false;
        justFinished = false;
        finishBadgeTimer.stop();
        errorText = "";
        activeUrl = job.url;
        activeSite = job.site;
        activeMode = job.mode;
        activeTitle = Helpers.shortUrl(job.url, 46);
        progress = 0;
        speed = "";
        eta = "";
        totalSize = "";

        dlProc.command = [
            "python3",
            plugin.path + "/ytdlp_runner.py",
            "--mode", job.mode,
            "--dir", downloadDir,
            "--quality", videoQuality,
            "--audio-format", audioFormat,
            "--url", job.url
        ];
        dlProc.running = true;
    }

    function _advanceQueue() {
        if (_unloading || isDownloading || queue.length === 0) return;
        var next = queue[0];
        queue = queue.slice(1);
        _startJob(next);
    }

    function _handleRunnerLine(line) {
        var trimmed = String(line || "").trim();
        if (trimmed === "" || trimmed.charAt(0) !== "{") return;
        var msg;
        try {
            msg = JSON.parse(trimmed);
        } catch (e) {
            return;
        }

        if (msg.event === "meta") {
            if (msg.title) activeTitle = String(msg.title);
            return;
        }

        if (msg.event === "progress") {
            isPostProcessing = (msg.phase === "postprocessing");
            if (typeof msg.percent === "number" && !isNaN(msg.percent)) {
                progress = Math.max(0, Math.min(100, msg.percent));
            }
            speed = String(msg.speed || "");
            eta = String(msg.eta || "");
            totalSize = String(msg.total || "");
            return;
        }

        if (msg.event === "done") {
            _receivedTerminalEvent = true;
            var job = _currentJob;
            var title = String(msg.title || activeTitle || (job ? Helpers.shortUrl(job.url, 42) : ""));
            var filepath = String(msg.filepath || "");
            var filename = String(msg.filename || "");
            var dir = String(msg.dir || downloadDir);

            lastCompletedTitle = title;
            lastCompletedDir = dir;
            lastCompletedFile = filepath;
            progress = 100;
            justFinished = true;
            finishBadgeTimer.restart();

            var entry = {
                id: Date.now() + "_" + Math.floor(Math.random() * 10000),
                title: title,
                url: job ? job.url : activeUrl,
                site: job ? job.site : activeSite,
                mode: job ? job.mode : activeMode,
                formatLabel: (job && job.mode === "audio") ? Helpers.audioFormatLabel(audioFormat) : "MP4",
                filepath: filepath,
                filename: filename,
                dir: dir,
                timestamp: Qt.formatTime(new Date(), "hh:mm")
            };
            var nextHist = [entry].concat(history);
            if (nextHist.length > 20) nextHist = nextHist.slice(0, 20);
            history = nextHist;
            _saveHistory();

            if (notifyOnComplete && plugin) {
                plugin.notify(
                    _t("notify.doneTitle", "Download complete"),
                    title,
                    { icon: "folder-download" }
                );
            }
            return;
        }

        if (msg.event === "cancelled") {
            _receivedTerminalEvent = true;
            return;
        }

        if (msg.event === "error") {
            _receivedTerminalEvent = true;
            var code = String(msg.code || "");
            if (code === "no_ytdlp") {
                errorText = _t("error.noYtdlp", "yt-dlp is not installed.");
            } else if (code === "no_ffmpeg") {
                errorText = _t("error.noFfmpeg", "ffmpeg is required for audio conversion.");
            } else {
                errorText = String(msg.message || _t("error.failed", "Download failed."));
            }
            if (notifyOnComplete && plugin) {
                plugin.notify(
                    _t("notify.errorTitle", "Download failed"),
                    errorText,
                    { icon: "dialog-error" }
                );
            }
        }
    }

    function openDownloadDir() {
        openFolder(downloadDir);
    }

    function openFolder(dirPath) {
        if (!plugin) return;
        var target = _expandHome(dirPath || downloadDir);
        if (target === "") return;
        plugin.openUrl(_toFileUrl(target));
    }

    function openFile(filePath, fallbackDir) {
        if (!plugin) return;
        var target = _expandHome(filePath || "");
        if (target !== "") {
            plugin.openUrl(_toFileUrl(target));
        } else if (fallbackDir) {
            openFolder(fallbackDir);
        }
    }

    function clearHistory() {
        history = [];
        _saveHistory();
    }

    function _loadHistory() {
        if (!plugin) return;
        try {
            var raw = historyFile.text();
            if (!raw || raw.trim() === "") return;
            var parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) history = parsed.slice(0, 20);
        } catch (e) {
            // Ignore corrupted history file
        }
    }

    function _saveHistory() {
        if (!plugin) return;
        try {
            historyFile.setText(JSON.stringify(history));
        } catch (e) {
            if (plugin) plugin.log.warn("Could not save download history: " + e);
        }
    }

    // Persistent event-driven Wayland clipboard watcher (zero CPU when idle)
    Process {
        id: clipWatchProc
        running: root.canExec && root.watchClipboard && !root._unloading && !root._noWlPaste && !!plugin
        command: plugin ? ["python3", plugin.path + "/clip_watch.py"] : []

        stdout: SplitParser {
            onRead: function(line) {
                var s = String(line || "").trim();
                if (s === "" || s.charAt(0) !== "{") return;
                try {
                    var msg = JSON.parse(s);
                    if (msg.event === "clip" && msg.text) {
                        root._applyClipboardText(msg.text, false);
                    } else if (msg.event === "error" && msg.code === "no_wl_paste") {
                        root._noWlPaste = true;
                    }
                } catch (e) {
                }
            }
        }

        onExited: function(code) {
            if (!root._unloading && root.canExec && root.watchClipboard && !root._noWlPaste && code !== 0) {
                clipRestartTimer.start();
            }
        }
    }

    Timer {
        id: clipRestartTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (!root._unloading && root.canExec && root.watchClipboard && !root._noWlPaste && !clipWatchProc.running) {
                // Re-arm watcher after transient Wayland clipboard reset
                root._noWlPaste = true;
                root._noWlPaste = false;
            }
        }
    }

    // Active yt-dlp download runner
    Process {
        id: dlProc
        running: false

        stdout: SplitParser {
            onRead: function(line) {
                root._handleRunnerLine(line);
            }
        }

        onExited: function(code) {
            var wasCancelling = root._cancelling;
            var hadTerminal = root._receivedTerminalEvent;
            root.isDownloading = false;
            root.isPostProcessing = false;
            root._cancelling = false;
            root._currentJob = null;
            root.speed = "";
            root.eta = "";

            if (!wasCancelling && !hadTerminal && code !== 0 && !root._unloading) {
                root.errorText = root._t("error.failed", "Download failed.");
            }
            root._advanceQueue();
        }
    }

    Timer {
        id: finishBadgeTimer
        interval: 6000
        repeat: false
        onTriggered: root.justFinished = false
    }

    FileView {
        id: historyFile
        path: plugin ? (plugin.dataDir + "/history.json") : ""
        preload: true
        printErrors: false
        onLoaded: root._loadHistory()
    }

    Ipc {
        function downloadVideo(url): string {
            return root.enqueueDownload(url || "", "video") ? "ok" : "error";
        }

        function downloadAudio(url): string {
            return root.enqueueDownload(url || "", "audio") ? "ok" : "error";
        }

        function cancel(): string {
            root.cancelDownload();
            return "ok";
        }

        function openFolder(): string {
            root.openDownloadDir();
            return "ok";
        }

        function status(): string {
            return JSON.stringify({
                downloading: root.isDownloading,
                progress: root.progress,
                title: root.activeTitle,
                detectedUrl: root.detectedUrl,
                detectedSite: root.detectedSite,
                queueCount: root.queue.length
            });
        }
    }

    onCanExecChanged: {
        if (!canExec && isDownloading) {
            cancelDownload();
        }
        if (canExec && watchClipboard && _noWlPaste) {
            _noWlPaste = false;
        }
    }

    onLoaded: {
        _loadHistory();
        if (!watchClipboard && canClipboard) {
            // Keep idle when clipboard watching is turned off
        }
    }

    onUnloading: {
        _unloading = true;
        finishBadgeTimer.stop();
        clipRestartTimer.stop();
        if (dlProc.running) dlProc.signal(15);
        if (clipWatchProc.running) clipWatchProc.signal(15);
    }

    Component.onDestruction: {
        _unloading = true;
        if (dlProc.running) dlProc.signal(15);
        if (clipWatchProc.running) clipWatchProc.signal(15);
    }
}
