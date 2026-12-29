import QtQuick
import QtQuick.Layouts
import qs.sdk
import "UrlHelpers.js" as Helpers

Popup {
    id: root

    readonly property var mainObj: plugin ? plugin.main : null
    readonly property var themeObj: plugin ? plugin.theme : null
    readonly property real radiusVal: themeObj ? themeObj.borderRadius : 12

    onShownChanged: {
        if (shown && mainObj) {
            mainObj.checkClipboardNow(false);
        }
    }

    function _qualityTag() {
        if (!mainObj) return "1080p";
        var q = mainObj.videoQuality;
        if (q === "best") return plugin ? plugin.t("settings.qualityBest", "Best") : "Best";
        return q + "p";
    }

    function _audioTag() {
        return Helpers.audioFormatLabel(mainObj ? mainObj.audioFormat : "mp3");
    }

    function _startManual(mode) {
        if (!mainObj) return;
        var val = manualInput.text.trim();
        if (val === "") return;
        if (mainObj.enqueueDownload(val, mode)) {
            manualInput.text = "";
        }
    }

    PluginCard {
        anchors.fill: parent
        baseColor: themeObj ? themeObj.base : "#1e1e2e"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: plugin.s(14)
            spacing: plugin.s(10)

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: plugin.s(8)

                PluginIcon {
                    text: "󰇚"
                    font.pixelSize: plugin.s(18)
                    color: themeObj ? themeObj.blue : "#89b4fa"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: plugin.s(1)

                    PluginText {
                        Layout.fillWidth: true
                        text: plugin.t("popup.title", "Downloads")
                        font.pixelSize: plugin.s(14)
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    PluginText {
                        Layout.fillWidth: true
                        text: mainObj ? mainObj.downloadDirRaw : "~/Downloads"
                        textFormat: Text.PlainText
                        font.pixelSize: plugin.s(11)
                        color: themeObj ? themeObj.subtext0 : "#a6adc8"
                        elide: Text.ElideMiddle
                    }
                }

                PluginIconButton {
                    icon: "󰑐"
                    size: plugin.s(28)
                    iconFontSize: plugin.s(14)
                    accentColor: themeObj ? themeObj.surface1 : "#45475a"
                    textColor: themeObj ? themeObj.text : "#cdd6f4"
                    onClicked: if (mainObj) mainObj.checkClipboardNow(true)
                }

                PluginIconButton {
                    icon: "󰉋"
                    size: plugin.s(28)
                    iconFontSize: plugin.s(14)
                    accentColor: themeObj ? themeObj.surface1 : "#45475a"
                    textColor: themeObj ? themeObj.text : "#cdd6f4"
                    onClicked: if (mainObj) mainObj.openDownloadDir()
                }
            }

            // Divider
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: themeObj ? themeObj.surface1 : "#45475a"
            }

            // Permission warning or Error card (solid surface0, no border)
            Rectangle {
                visible: !mainObj || !mainObj.canExec || mainObj.errorText !== ""
                Layout.fillWidth: true
                implicitHeight: errRow.implicitHeight + plugin.s(16)
                radius: root.radiusVal
                color: themeObj ? themeObj.surface0 : "#313244"

                RowLayout {
                    id: errRow
                    anchors.fill: parent
                    anchors.margins: plugin.s(8)
                    spacing: plugin.s(8)

                    PluginIcon {
                        text: "󰀦"
                        font.pixelSize: plugin.s(15)
                        color: themeObj ? themeObj.red : "#f38ba8"
                    }

                    PluginText {
                        Layout.fillWidth: true
                        text: (!mainObj || !mainObj.canExec)
                            ? plugin.t("error.noExec", "Command execution permission is required.")
                            : mainObj.errorText
                        textFormat: Text.PlainText
                        font.pixelSize: plugin.s(11)
                        wrapMode: Text.WordWrap
                        color: themeObj ? themeObj.text : "#cdd6f4"
                    }

                    PluginIconButton {
                        visible: !!(mainObj && mainObj.canExec && mainObj.errorText !== "")
                        icon: "󰅖"
                        size: plugin.s(22)
                        iconFontSize: plugin.s(12)
                        accentColor: themeObj ? themeObj.surface1 : "#45475a"
                        textColor: themeObj ? themeObj.subtext0 : "#a6adc8"
                        onClicked: if (mainObj) mainObj.clearError()
                    }
                }
            }

            // Active download card
            Rectangle {
                visible: !!(mainObj && mainObj.isDownloading)
                Layout.fillWidth: true
                implicitHeight: activeCol.implicitHeight + plugin.s(20)
                radius: root.radiusVal
                color: themeObj ? themeObj.surface0 : "#313244"

                ColumnLayout {
                    id: activeCol
                    anchors.fill: parent
                    anchors.margins: plugin.s(10)
                    spacing: plugin.s(6)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: plugin.s(8)

                        PluginIcon {
                            text: mainObj && mainObj.activeMode === "audio" ? "󰎈" : "󰕧"
                            font.pixelSize: plugin.s(15)
                            color: themeObj
                                ? (mainObj && mainObj.activeMode === "audio" ? themeObj.mauve : themeObj.blue)
                                : "#89b4fa"
                        }

                        PluginText {
                            Layout.fillWidth: true
                            text: mainObj ? mainObj.activeTitle : ""
                            textFormat: Text.PlainText
                            font.pixelSize: plugin.s(12)
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        PluginIconButton {
                            icon: "󰅖"
                            size: plugin.s(24)
                            iconFontSize: plugin.s(13)
                            accentColor: themeObj ? themeObj.surface1 : "#45475a"
                            textColor: themeObj ? themeObj.red : "#f38ba8"
                            onClicked: if (mainObj) mainObj.cancelDownload()
                        }
                    }

                    // Progress track
                    Rectangle {
                        Layout.fillWidth: true
                        height: plugin.s(6)
                        radius: plugin.s(3)
                        color: themeObj ? themeObj.surface1 : "#45475a"
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: mainObj && mainObj.isPostProcessing
                                ? parent.width
                                : Math.round(parent.width * Math.max(0, Math.min(100, mainObj ? mainObj.progress : 0)) / 100)
                            radius: parent.radius
                            color: themeObj
                                ? (mainObj && mainObj.isPostProcessing ? themeObj.mauve : themeObj.blue)
                                : "#89b4fa"

                            Behavior on width {
                                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: plugin.s(6)

                        PluginText {
                            Layout.fillWidth: true
                            text: {
                                if (!mainObj) return "";
                                if (mainObj.isPostProcessing) {
                                    return plugin.t("status.converting", "Converting / merging...");
                                }
                                var p = [Math.round(mainObj.progress) + "%"];
                                if (mainObj.totalSize) p.push(mainObj.totalSize);
                                if (mainObj.speed) p.push(mainObj.speed);
                                if (mainObj.eta) p.push("ETA " + mainObj.eta);
                                return p.join(" · ");
                            }
                            font.pixelSize: plugin.s(11)
                            color: themeObj ? themeObj.subtext0 : "#a6adc8"
                            elide: Text.ElideRight
                        }

                        PluginText {
                            visible: !!(mainObj && mainObj.queue && mainObj.queue.length > 0)
                            text: "+" + (mainObj ? mainObj.queue.length : 0)
                            font.pixelSize: plugin.s(11)
                            font.bold: true
                            color: themeObj ? themeObj.blue : "#89b4fa"
                        }
                    }
                }
            }

            // Detected clipboard link card
            Rectangle {
                visible: !!(mainObj && mainObj.hasDetectedLink)
                Layout.fillWidth: true
                implicitHeight: clipCol.implicitHeight + plugin.s(20)
                radius: root.radiusVal
                color: themeObj ? themeObj.surface0 : "#313244"

                ColumnLayout {
                    id: clipCol
                    anchors.fill: parent
                    anchors.margins: plugin.s(10)
                    spacing: plugin.s(8)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: plugin.s(8)

                        PluginIcon {
                            text: mainObj ? mainObj.detectedIcon : "󰇚"
                            font.pixelSize: plugin.s(16)
                            color: themeObj ? themeObj.blue : "#89b4fa"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: plugin.s(1)

                            PluginText {
                                Layout.fillWidth: true
                                text: (mainObj ? mainObj.detectedSiteLabel : "") + " · " + plugin.t("popup.clipboardLink", "Clipboard link")
                                font.pixelSize: plugin.s(12)
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            PluginText {
                                Layout.fillWidth: true
                                text: mainObj ? Helpers.shortUrl(mainObj.detectedUrl, 44) : ""
                                textFormat: Text.PlainText
                                font.pixelSize: plugin.s(11)
                                color: themeObj ? themeObj.subtext0 : "#a6adc8"
                                elide: Text.ElideMiddle
                            }
                        }

                        PluginIconButton {
                            icon: "󰅖"
                            size: plugin.s(22)
                            iconFontSize: plugin.s(12)
                            accentColor: themeObj ? themeObj.surface1 : "#45475a"
                            textColor: themeObj ? themeObj.subtext0 : "#a6adc8"
                            onClicked: if (mainObj) mainObj.dismissDetectedLink()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: plugin.s(8)

                        PluginButton {
                            Layout.fillWidth: true
                            enabled: !!(mainObj && mainObj.canExec)
                            icon: "󰕧"
                            text: plugin.t("action.video", "Video") + " (MP4 · " + root._qualityTag() + ")"
                            accentColor: themeObj ? themeObj.surface1 : "#45475a"
                            onClicked: if (mainObj) mainObj.enqueueDownload(mainObj.detectedUrl, "video")
                        }

                        PluginButton {
                            Layout.fillWidth: true
                            enabled: !!(mainObj && mainObj.canExec)
                            icon: "󰎈"
                            text: plugin.t("action.audio", "Audio") + " (" + root._audioTag() + ")"
                            accentColor: themeObj ? themeObj.surface1 : "#45475a"
                            onClicked: if (mainObj) mainObj.enqueueDownload(mainObj.detectedUrl, "audio")
                        }
                    }
                }
            }

            // Manual URL paste/entry row
            RowLayout {
                Layout.fillWidth: true
                spacing: plugin.s(6)

                PluginInput {
                    id: manualInput
                    Layout.fillWidth: true
                    placeholderText: plugin.t("popup.pastePlaceholder", "Paste media link...")
                    onAccepted: root._startManual("video")
                }

                PluginIconButton {
                    icon: "󰕧"
                    size: plugin.s(32)
                    iconFontSize: plugin.s(15)
                    enabled: !!(mainObj && mainObj.canExec && manualInput.text.trim() !== "")
                    opacity: enabled ? 1.0 : 0.45
                    accentColor: themeObj ? themeObj.surface1 : "#45475a"
                    textColor: themeObj ? themeObj.blue : "#89b4fa"
                    onClicked: root._startManual("video")
                }

                PluginIconButton {
                    icon: "󰎈"
                    size: plugin.s(32)
                    iconFontSize: plugin.s(15)
                    enabled: !!(mainObj && mainObj.canExec && manualInput.text.trim() !== "")
                    opacity: enabled ? 1.0 : 0.45
                    accentColor: themeObj ? themeObj.surface1 : "#45475a"
                    textColor: themeObj ? themeObj.mauve : "#cba6f7"
                    onClicked: root._startManual("audio")
                }
            }

            // Scrollable queue + recent downloads area
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    id: scrollArea
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: scrollCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: scrollCol
                        width: scrollArea.width
                        spacing: plugin.s(8)

                        // Queued items (inside scrolling view so large queues never overflow)
                        ColumnLayout {
                            visible: !!(mainObj && mainObj.queue && mainObj.queue.length > 0)
                            Layout.fillWidth: true
                            spacing: plugin.s(6)

                            PluginText {
                                Layout.fillWidth: true
                                text: plugin.t("status.queued", "Queued") + " (" + (mainObj && mainObj.queue ? mainObj.queue.length : 0) + ")"
                                font.pixelSize: plugin.s(12)
                                font.bold: true
                                color: themeObj ? themeObj.subtext0 : "#a6adc8"
                            }

                            Repeater {
                                model: mainObj ? mainObj.queue : []

                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: plugin.s(34)
                                    radius: root.radiusVal
                                    color: themeObj ? themeObj.surface0 : "#313244"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: plugin.s(10)
                                        anchors.rightMargin: plugin.s(6)
                                        spacing: plugin.s(8)

                                        PluginIcon {
                                            text: modelData.mode === "audio" ? "󰎈" : "󰕧"
                                            font.pixelSize: plugin.s(13)
                                            color: themeObj ? themeObj.subtext0 : "#a6adc8"
                                        }

                                        PluginText {
                                            Layout.fillWidth: true
                                            text: Helpers.shortUrl(modelData.url, 40)
                                            textFormat: Text.PlainText
                                            font.pixelSize: plugin.s(11)
                                            color: themeObj ? themeObj.text : "#cdd6f4"
                                            elide: Text.ElideRight
                                        }

                                        PluginIconButton {
                                            icon: "󰅖"
                                            size: plugin.s(22)
                                            iconFontSize: plugin.s(11)
                                            accentColor: themeObj ? themeObj.surface1 : "#45475a"
                                            textColor: themeObj ? themeObj.subtext0 : "#a6adc8"
                                            onClicked: if (mainObj) mainObj.removeFromQueue(modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        // Recent downloads header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: plugin.s(6)

                            PluginText {
                                Layout.fillWidth: true
                                text: plugin.t("popup.recent", "Recent")
                                font.pixelSize: plugin.s(12)
                                font.bold: true
                                color: themeObj ? themeObj.subtext0 : "#a6adc8"
                            }

                            PluginButton {
                                visible: !!(mainObj && mainObj.history && mainObj.history.length > 0)
                                text: plugin.t("popup.clear", "Clear")
                                implicitHeight: plugin.s(26)
                                horizontalPadding: plugin.s(10)
                                textFontSize: plugin.s(11)
                                accentColor: themeObj ? themeObj.surface1 : "#45475a"
                                onClicked: if (mainObj) mainObj.clearHistory()
                            }
                        }

                        // Empty state
                        ColumnLayout {
                            visible: (!mainObj || !mainObj.history || mainObj.history.length === 0) && (!mainObj || !mainObj.queue || mainObj.queue.length === 0)
                            Layout.fillWidth: true
                            Layout.topMargin: plugin.s(22)
                            spacing: plugin.s(6)

                            PluginIcon {
                                Layout.alignment: Qt.AlignHCenter
                                text: "󰇚"
                                font.pixelSize: plugin.s(26)
                                color: themeObj ? themeObj.subtext0 : "#a6adc8"
                                opacity: 0.65
                            }

                            PluginText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: plugin.t("popup.empty", "Copy a YouTube, TikTok, X, Twitch, or Instagram link to download it in one click.")
                                font.pixelSize: plugin.s(11)
                                color: themeObj ? themeObj.subtext0 : "#a6adc8"
                            }
                        }

                        // Recent downloads rows with hover feedback
                        Repeater {
                            model: mainObj ? mainObj.history : []

                            delegate: Rectangle {
                                id: histRow
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: plugin.s(46)
                                radius: root.radiusVal
                                color: histMouse.containsMouse
                                    ? (themeObj ? themeObj.surface1 : "#45475a")
                                    : (themeObj ? themeObj.surface0 : "#313244")

                                Behavior on color {
                                    ColorAnimation { duration: 110 }
                                }

                                MouseArea {
                                    id: histMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (mainObj) mainObj.openFile(modelData.filepath, modelData.dir)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: plugin.s(10)
                                    anchors.rightMargin: plugin.s(8)
                                    spacing: plugin.s(8)

                                    PluginIcon {
                                        text: modelData.mode === "audio" ? "󰎈" : "󰕧"
                                        font.pixelSize: plugin.s(15)
                                        color: themeObj
                                            ? (modelData.mode === "audio" ? themeObj.mauve : themeObj.green)
                                            : "#a6e3a1"
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: plugin.s(1)

                                        PluginText {
                                            Layout.fillWidth: true
                                            text: modelData.title || modelData.filename || Helpers.shortUrl(modelData.url, 36)
                                            textFormat: Text.PlainText
                                            font.pixelSize: plugin.s(12)
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        PluginText {
                                            Layout.fillWidth: true
                                            text: {
                                                var meta = Helpers.siteMeta(modelData.site);
                                                var parts = [modelData.formatLabel || (modelData.mode === "audio" ? "MP3" : "MP4"), meta.label];
                                                if (modelData.timestamp) parts.push(modelData.timestamp);
                                                return parts.join(" · ");
                                            }
                                            font.pixelSize: plugin.s(10)
                                            color: themeObj ? themeObj.subtext0 : "#a6adc8"
                                            elide: Text.ElideRight
                                        }
                                    }

                                    PluginIconButton {
                                        icon: "󰉋"
                                        size: plugin.s(28)
                                        iconFontSize: plugin.s(14)
                                        accentColor: themeObj ? themeObj.surface1 : "#45475a"
                                        textColor: themeObj ? themeObj.text : "#cdd6f4"
                                        onClicked: if (mainObj) mainObj.openFolder(modelData.dir)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
