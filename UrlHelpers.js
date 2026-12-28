.pragma library

var SITE_META = {
    youtube: { label: "YouTube", icon: "󰗃" },
    tiktok: { label: "TikTok", icon: "󰝚" },
    x: { label: "X", icon: "󰕄" },
    twitch: { label: "Twitch", icon: "󰕃" },
    instagram: { label: "Instagram", icon: "󰋾" },
    other: { label: "Web", icon: "󰖟" }
};

function stripAnsi(s) {
    return String(s || "").replace(/\x1b\[[0-9;?]*[ -/]*[@-~]/g, "");
}

function cleanUrlToken(raw) {
    var s = String(raw || "").trim();
    // Strip wrapping angle brackets or quotes and trailing sentence punctuation
    s = s.replace(/^[<("'`\[]+/, "");
    s = s.replace(/[>)"'`\].,;:!?]+$/, "");
    return s;
}

function parseUrlParts(url) {
    var m = /^https?:\/\/([^\/?#\s]+)(\/[^?#\s]*)?(\?[^#\s]*)?(#\S*)?$/i.exec(url);
    if (!m) return null;
    var host = m[1].toLowerCase();
    // Strip port if any
    var colon = host.indexOf(":");
    if (colon >= 0) host = host.slice(0, colon);
    // Reject credentials in URL authority for safety
    if (host.indexOf("@") >= 0) return null;
    var path = m[2] || "/";
    return { host: host, path: path, query: m[3] || "" };
}

function classifySupported(url) {
    var parts = parseUrlParts(url);
    if (!parts) return null;
    var h = parts.host;
    var p = parts.path;
    var q = parts.query;

    // YouTube
    if (h === "youtu.be") {
        if (p.length > 1) return "youtube";
        return null;
    }
    if (h === "youtube.com" || h === "www.youtube.com" || h === "m.youtube.com" || h === "music.youtube.com" || h === "youtube-nocookie.com" || h === "www.youtube-nocookie.com") {
        if (p.indexOf("/watch") === 0 && q.indexOf("v=") >= 0) return "youtube";
        if (/^\/(shorts|live|embed|v|clip)\/[^\/]+/i.test(p)) return "youtube";
        if (p.indexOf("/playlist") === 0 && q.indexOf("list=") >= 0) return "youtube";
        return null;
    }

    // TikTok
    if (h === "vm.tiktok.com" || h === "vt.tiktok.com") {
        if (p.length > 1) return "tiktok";
        return null;
    }
    if (h === "tiktok.com" || h === "www.tiktok.com" || h === "m.tiktok.com") {
        if (/^\/@[^\/]+\/(video|photo)\/\d+/i.test(p) || /^\/t\/[^\/]+/i.test(p) || /^\/v\/\d+/i.test(p)) {
            return "tiktok";
        }
        return null;
    }

    // X / Twitter
    if (h === "x.com" || h === "www.x.com" || h === "mobile.x.com" ||
        h === "twitter.com" || h === "www.twitter.com" || h === "mobile.twitter.com" ||
        h === "fxtwitter.com" || h === "vxtwitter.com" || h === "fixupx.com") {
        if (/^\/[^\/]+\/status(es)?\/\d+/i.test(p) || /^\/i\/(status|broadcasts|spaces)\/[^\/]+/i.test(p)) {
            return "x";
        }
        return null;
    }

    // Twitch
    if (h === "clips.twitch.tv") {
        if (p.length > 1) return "twitch";
        return null;
    }
    if (h === "twitch.tv" || h === "www.twitch.tv" || h === "m.twitch.tv") {
        if (/^\/videos\/\d+/i.test(p) || /^\/[^\/]+\/clip\/[^\/]+/i.test(p) || /^\/[a-zA-Z0-9_]{2,32}\/?$/.test(p)) {
            if (!/^\/(directory|downloads|jobs|p|settings|subscriptions|wallet|inventory|drops|turbo)\/?$/i.test(p)) {
                return "twitch";
            }
        }
        return null;
    }

    // Instagram
    if (h === "instagram.com" || h === "www.instagram.com" || h === "m.instagram.com" || h === "instagr.am") {
        if (/^\/(reel|reels|p|tv|stories)\/[^\/]+/i.test(p)) return "instagram";
        return null;
    }

    return null;
}

// Extract the first supported media URL from arbitrary clipboard text
function extractSupportedUrl(text) {
    var s = String(text || "");
    if (s.length === 0 || s.length > 8192) return null;
    var re = /https?:\/\/[^\s<>"{}|\\^`\[\]]+/gi;
    var match;
    while ((match = re.exec(s)) !== null) {
        var candidate = cleanUrlToken(match[0]);
        var site = classifySupported(candidate);
        if (site) {
            var meta = SITE_META[site] || SITE_META.other;
            return {
                url: candidate,
                site: site,
                siteLabel: meta.label,
                icon: meta.icon
            };
        }
    }
    return null;
}

// Validate any http(s) URL (for manual paste/entry in popup or launcher)
function parseManualUrl(text) {
    var s = String(text || "").trim();
    if (s === "" || s.length > 2048) return null;
    var re = /https?:\/\/[^\s<>"{}|\\^`\[\]]+/i;
    var m = re.exec(s);
    if (!m) return null;
    var candidate = cleanUrlToken(m[0]);
    if (!parseUrlParts(candidate)) return null;
    var site = classifySupported(candidate) || "other";
    var meta = SITE_META[site] || SITE_META.other;
    return {
        url: candidate,
        site: site,
        siteLabel: meta.label,
        icon: meta.icon
    };
}

function siteMeta(site) {
    return SITE_META[site] || SITE_META.other;
}

function shortUrl(url, maxLen) {
    var limit = maxLen || 48;
    var s = String(url || "").replace(/^https?:\/\/(www\.)?/i, "");
    if (s.length <= limit) return s;
    return s.slice(0, limit - 1) + "…";
}

function audioFormatLabel(fmt) {
    var f = String(fmt || "mp3").toLowerCase();
    if (f === "opus") return "Opus";
    if (f === "m4a") return "M4A";
    return "MP3";
}
