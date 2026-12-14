import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    readonly property bool use24Hour: Plasmoid.configuration.use24Hour || false
    readonly property bool showSeconds: Plasmoid.configuration.showSeconds || false
    readonly property bool stencilStyle: Plasmoid.configuration.stencilStyle !== undefined ? Plasmoid.configuration.stencilStyle : true
    readonly property bool autoScale: Plasmoid.configuration.autoScale !== undefined ? Plasmoid.configuration.autoScale : true
    readonly property int manualDaySize: Plasmoid.configuration.dayScale || 68
    readonly property color mainColor: Plasmoid.configuration.textColor || "#FFFFFF"
    readonly property string alignMode: Plasmoid.configuration.alignmentMode || "center"
    readonly property bool showWeather: Plasmoid.configuration.showWeather !== undefined ? Plasmoid.configuration.showWeather : true
    readonly property bool showCityName: Plasmoid.configuration.showCityName !== undefined ? Plasmoid.configuration.showCityName : true
    readonly property string cityName: Plasmoid.configuration.cityName || "Valledupar"
    readonly property bool showBattery: Plasmoid.configuration.showBattery !== undefined ? Plasmoid.configuration.showBattery : true
    readonly property bool showMusicPulse: Plasmoid.configuration.showMusicPulse !== undefined ? Plasmoid.configuration.showMusicPulse : true

    property string dayText: ""
    property string shortDayText: ""
    property string dayNumText: ""
    property string dateText: ""
    property string timeText: ""
    property string compactTimeText: ""
    property string weatherLine: ""
    property string batteryBadge: ""
    property bool copiedNotice: false
    property bool weatherRefreshing: false

    property real cachedLat: NaN
    property real cachedLon: NaN
    property string cachedCityQuery: ""

    readonly property var daysEs: ["DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"]
    readonly property var shortDaysEs: ["DOM", "LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB"]
    readonly property var monthsEs: ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"]

    Mpris.Mpris2Model { id: mprisModel }
    readonly property bool isMusicPlaying: mprisModel.currentPlayer && mprisModel.currentPlayer.playbackStatus === Mpris.PlaybackStatus.Playing

    TextEdit {
        id: clipboardHelper
        visible: false
    }

    Timer {
        id: copiedTimer
        interval: 1200
        onTriggered: root.copiedNotice = false
    }

    function copyDateTime() {
        const cleanTime = compactTimeText;
        clipboardHelper.text = dateText + " • " + cleanTime;
        clipboardHelper.selectAll();
        clipboardHelper.copy();
        copiedNotice = true;
        copiedTimer.restart();
    }

    Plasma5Support.DataSource {
        id: batterySource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            const out = (data["stdout"] || "").trim();
            if (out && !isNaN(parseInt(out))) {
                root.batteryBadge = "BAT " + parseInt(out) + "%";
            } else {
                root.batteryBadge = "";
            }
            disconnectSource(sourceName);
        }
    }

    function checkBattery() {
        if (!showBattery) { batteryBadge = ""; return; }
        batterySource.connectSource("cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n 1");
    }
    function weatherLabel(code) {
        if (code === 0) return "DESPEJADO";
        if (code <= 3) return "NUBLADO";
        if (code <= 48) return "NIEBLA";
        if (code <= 67) return "LLUVIA";
        if (code <= 77) return "NIEVE";
        if (code <= 82) return "CHUBASCOS";
        return "TORMENTA";
    }

    function requestForecast(lat, lon) {
        const wXhr = new XMLHttpRequest();
        wXhr.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon + "&current_weather=true");
        wXhr.onreadystatechange = function() {
            if (wXhr.readyState === XMLHttpRequest.DONE) {
                weatherRefreshing = false;
                if (wXhr.status === 200) {
                    try {
                        const w = JSON.parse(wXhr.responseText);
                        if (w.current_weather) {
                            const base = Math.round(w.current_weather.temperature) + "°C " + weatherLabel(w.current_weather.weathercode);
                            weatherLine = showCityName ? (base + "  •  " + cityName.trim().toUpperCase()) : base;
                        }
                    } catch (e) {}
                }
            }
        };
        wXhr.send();
    }

    function fetchWeather() {
        const q = cityName.trim();
        if (!showWeather || !q) { weatherLine = ""; return; }
        weatherRefreshing = true;
        if (!isNaN(cachedLat) && !isNaN(cachedLon) && cachedCityQuery === q.toLowerCase()) {
            requestForecast(cachedLat, cachedLon);
            return;
        }
        const geoXhr = new XMLHttpRequest();
        geoXhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(q) + "&count=1&language=es");
        geoXhr.onreadystatechange = function() {
            if (geoXhr.readyState === XMLHttpRequest.DONE) {
                if (geoXhr.status === 200) {
                    try {
                        const g = JSON.parse(geoXhr.responseText);
                        if (g.results && g.results.length > 0) {
                            cachedLat = g.results[0].latitude;
                            cachedLon = g.results[0].longitude;
                            cachedCityQuery = q.toLowerCase();
                            requestForecast(cachedLat, cachedLon);
                            return;
                        }
                    } catch (e) {}
                }
                weatherRefreshing = false;
            }
        };
        geoXhr.send();
    }

    function updateClock() {
        const now = new Date();
        const newDay = daysEs[now.getDay()];
        if (newDay !== dayText) {
            dayText = newDay;
            shortDayText = shortDaysEs[now.getDay()];
            dayCanvas.requestPaint();
        }
        dayNumText = String(now.getDate()).padStart(2, "0");
        dateText = dayNumText + " " + monthsEs[now.getMonth()] + " " + now.getFullYear();
        let h = now.getHours();
        const m = String(now.getMinutes()).padStart(2, "0");
        const s = String(now.getSeconds()).padStart(2, "0");
        if (use24Hour) {
            compactTimeText = String(h).padStart(2, "0") + ":" + m + (showSeconds ? ":" + s : "");
        } else {
            const ampm = h >= 12 ? "PM" : "AM";
            h = h % 12; if (h === 0) h = 12;
            compactTimeText = String(h).padStart(2, "0") + ":" + m + (showSeconds ? ":" + s : "") + " " + ampm;
        }
        timeText = "—  " + compactTimeText + "  —";
    }

    readonly property string metaBottomText: {
        let parts = [];
        if (showWeather && weatherLine) parts.push(weatherLine);
        if (showBattery && batteryBadge) parts.push(batteryBadge);
        return parts.join("  •  ");
    }

    Component.onCompleted: { updateClock(); fetchWeather(); checkBattery(); }
    onCityNameChanged: { cachedLat = NaN; cachedLon = NaN; fetchWeather(); }
    onShowWeatherChanged: { if (showWeather) fetchWeather(); else weatherLine = ""; }
    onShowCityNameChanged: fetchWeather()
    onShowBatteryChanged: checkBattery()
    onStencilStyleChanged: dayCanvas.requestPaint()
    onMainColorChanged: dayCanvas.requestPaint()

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.updateClock() }
    Timer { interval: 1800000; running: root.showWeather; repeat: true; onTriggered: root.fetchWeather() }
    Timer { interval: 60000; running: root.showBattery; repeat: true; onTriggered: root.checkBattery() }
    compactRepresentation: Item {
        id: compactBox
        readonly property int fixedW: root.showSeconds ? 225 : 195
        Layout.fillHeight: true
        Layout.minimumWidth: fixedW
        Layout.preferredWidth: fixedW
        Layout.maximumWidth: fixedW
        clip: true

        Text {
            anchors.centerIn: parent
            text: root.copiedNotice ? "COPIADO" : (root.shortDayText + " " + root.dayNumText + "  •  " + root.compactTimeText)
            color: root.mainColor
            font.pixelSize: Math.max(12, Math.round(compactBox.height * 0.36))
            font.weight: Font.DemiBold
            font.letterSpacing: 1.2
            font.features: { "tnum": 1 }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.copyDateTime()
        }
    }

    fullRepresentation: Item {
        id: container
        Layout.minimumWidth: 360; Layout.minimumHeight: 170
        Layout.preferredWidth: 620; Layout.preferredHeight: 245
        clip: true

        readonly property int effectiveDaySize: root.autoScale
            ? Math.max(30, Math.min(124, Math.round(Math.min(width / 9.2, height * 0.38))))
            : root.manualDaySize
        readonly property int itemAlign: root.alignMode === "left" ? Qt.AlignLeft : (root.alignMode === "right" ? Qt.AlignRight : Qt.AlignHCenter)

        onEffectiveDaySizeChanged: dayCanvas.requestPaint()
        onWidthChanged: dayCanvas.requestPaint()

        ColumnLayout {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: Math.max(6, Math.round(container.effectiveDaySize * 0.10))

            Canvas {
                id: dayCanvas
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(container.effectiveDaySize * 1.24)
                antialiasing: true
                renderTarget: Canvas.FramebufferObject

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    if (!root.dayText || width <= 0 || height <= 0) return;

                    const fSize = container.effectiveDaySize;
                    const strokeW = Math.max(3.0, fSize * 0.115);
                    const glyphW = fSize * 0.62;
                    const glyphH = fSize * 0.86;
                    const gap = fSize * 0.28;

                    const chars = root.dayText.split("");
                    const getAdvance = (ch) => {
                        if (ch === "I" || ch === "Í") return strokeW * 1.4;
                        if (ch === "M" || ch === "W") return glyphW * 1.28;
                        return glyphW;
                    };

                    let totalW = 0;
                    for (let i = 0; i < chars.length; i++) {
                        totalW += getAdvance(chars[i]) + (i < chars.length - 1 ? gap : 0);
                    }

                    let startX = (width - totalW) / 2;
                    if (root.alignMode === "left") startX = 6;
                    else if (root.alignMode === "right") startX = width - totalW - 6;

                    const top = (height - glyphH) * 0.5;
                    const bot = top + glyphH;
                    const midY = top + glyphH * 0.5;

                    ctx.save();
                    ctx.shadowColor = "rgba(0, 0, 0, 0.52)";
                    ctx.shadowBlur = Math.max(6, fSize * 0.14);
                    ctx.shadowOffsetY = 3;

                    if (!root.stencilStyle) {
                        ctx.font = "800 " + fSize + "px sans-serif";
                        ctx.textBaseline = "middle";
                        ctx.fillStyle = root.mainColor.toString();
                        ctx.textAlign = root.alignMode === "left" ? "left" : (root.alignMode === "right" ? "right" : "center");
                        const tx = root.alignMode === "left" ? 6 : (root.alignMode === "right" ? width - 6 : width * 0.5);
                        ctx.fillText(root.dayText, tx, height * 0.52);
                        ctx.restore();
                        return;
                    }

                    ctx.strokeStyle = root.mainColor.toString();
                    ctx.fillStyle = root.mainColor.toString();
                    ctx.lineWidth = strokeW;
                    ctx.lineCap = "butt";
                    ctx.lineJoin = "bevel";

                    let x = startX;
                    for (let i = 0; i < chars.length; i++) {
                        const ch = chars[i];
                        const w = getAdvance(ch);
                        const r = x + w;
                        const cx = x + w * 0.5;
                        const inset = strokeW * 0.5;
                        const tY = top + inset;
                        const bY = bot - inset;

                        ctx.beginPath();
                        if (ch === "D") {
                            const rad = (bY - tY) * 0.5;
                            const arcCx = x + w - rad - inset;
                            ctx.moveTo(x + w * 0.18, tY);
                            ctx.lineTo(arcCx, tY);
                            ctx.arc(arcCx, midY, rad, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(x + w * 0.18, bY);
                        } else if (ch === "O") {
                            const rad = (bY - tY) * 0.5;
                            ctx.arc(cx, midY, rad, -Math.PI * 0.32, Math.PI * 1.38, false);
                        } else if (ch === "M") {
                            ctx.moveTo(x + inset, bot);
                            ctx.lineTo(x + inset, tY);
                            ctx.lineTo(cx, midY + strokeW * 0.25);
                            ctx.lineTo(r - inset, top);
                        } else if (ch === "I" || ch === "Í") {
                            ctx.moveTo(cx, top);
                            ctx.lineTo(cx, bot);
                            if (ch === "Í") {
                                ctx.moveTo(cx - strokeW * 0.25, top - strokeW * 0.85);
                                ctx.lineTo(cx + strokeW * 0.85, top - strokeW * 1.55);
                            }
                        } else if (ch === "N") {
                            ctx.moveTo(x + inset, tY);
                            ctx.lineTo(r - inset, bY);
                            ctx.lineTo(r - inset, top);
                        } else if (ch === "G") {
                            const rad = (bY - tY) * 0.5;
                            ctx.arc(cx, midY, rad, -Math.PI * 0.22, Math.PI * 0.48, true);
                            ctx.lineTo(r - inset, midY + strokeW * 0.15);
                            ctx.lineTo(r - inset, bot);
                        } else if (ch === "L") {
                            ctx.moveTo(x + inset, top);
                            ctx.lineTo(x + inset, bot);
                            ctx.moveTo(x + strokeW * 1.55, bY);
                            ctx.lineTo(r, bY);
                        } else if (ch === "U") {
                            const rad = (w - strokeW) * 0.5;
                            const arcCy = bY - rad;
                            ctx.moveTo(x + inset, top);
                            ctx.lineTo(x + inset, arcCy);
                            ctx.arc(cx, arcCy, rad, Math.PI, 0.08, true);
                        } else if (ch === "E" || ch === "É") {
                            ctx.moveTo(x, tY);
                            ctx.lineTo(r, tY);
                            ctx.moveTo(x + strokeW * 0.35, midY);
                            ctx.lineTo(r - strokeW * 0.25, midY);
                            ctx.moveTo(x, bY);
                            ctx.lineTo(r, bY);
                            if (ch === "É") {
                                ctx.moveTo(cx - strokeW * 0.25, top - strokeW * 0.85);
                                ctx.lineTo(cx + strokeW * 0.85, top - strokeW * 1.55);
                            }
                        } else if (ch === "S") {
                            const rArc = (bY - tY) * 0.25;
                            const topCy = tY + rArc;
                            const botCy = bY - rArc;
                            ctx.moveTo(cx + rArc * 0.85, topCy - rArc * 0.52);
                            ctx.arc(cx, topCy, rArc, -Math.PI * 0.18, Math.PI * 0.5, true);
                            ctx.arc(cx, botCy, rArc, -Math.PI * 0.5, Math.PI * 0.82, false);
                        } else if (ch === "A" || ch === "Á") {
                            ctx.moveTo(x + inset, bot);
                            ctx.lineTo(cx, tY);
                            ctx.lineTo(r - inset, bot);
                            ctx.moveTo(cx + strokeW * 0.15, bY - strokeW * 1.25);
                            ctx.lineTo(r - strokeW * 0.95, bY - strokeW * 1.25);
                            if (ch === "Á") {
                                ctx.moveTo(cx - strokeW * 0.25, top - strokeW * 0.85);
                                ctx.lineTo(cx + strokeW * 0.85, top - strokeW * 1.55);
                            }
                        } else if (ch === "R") {
                            const rArc = (midY - tY) * 0.5;
                            const arcCx = cx + strokeW * 0.15;
                            ctx.moveTo(x + w * 0.22, tY);
                            ctx.lineTo(arcCx, tY);
                            ctx.arc(arcCx, tY + rArc, rArc, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(x + w * 0.35, midY);
                            ctx.moveTo(arcCx + strokeW * 0.1, midY + inset * 0.5);
                            ctx.lineTo(r - inset, bot);
                        } else if (ch === "T") {
                            ctx.moveTo(x, tY);
                            ctx.lineTo(r, tY);
                            ctx.moveTo(cx, tY + strokeW * 1.35);
                            ctx.lineTo(cx, bot);
                        } else if (ch === "C") {
                            const rad = (bY - tY) * 0.5;
                            ctx.arc(cx + strokeW * 0.25, midY, rad, -Math.PI * 0.28, Math.PI * 0.28, true);
                        } else if (ch === "J") {
                            const rad = (w - strokeW) * 0.48;
                            const arcCy = bY - rad;
                            ctx.moveTo(r - inset, top);
                            ctx.lineTo(r - inset, arcCy);
                            ctx.arc(r - inset - rad, arcCy, rad, 0, Math.PI * 0.85, false);
                        } else if (ch === "V") {
                            ctx.moveTo(x + inset, top);
                            ctx.lineTo(cx, bY);
                            ctx.moveTo(r - inset, top);
                            ctx.lineTo(cx + strokeW * 0.65, midY + strokeW * 0.5);
                        } else if (ch === "B") {
                            const r1 = (midY - tY) * 0.5;
                            const arcCx = cx + strokeW * 0.1;
                            ctx.moveTo(x + w * 0.22, tY);
                            ctx.lineTo(arcCx, tY);
                            ctx.arc(arcCx, tY + r1, r1, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.moveTo(x + w * 0.22, midY);
                            ctx.lineTo(arcCx, midY);
                            ctx.arc(arcCx, midY + r1, r1, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(x + w * 0.22, bY);
                        }
                        ctx.stroke();
                        x += w + gap;
                    }
                    ctx.restore();
                }
            }

            Text {
                Layout.alignment: container.itemAlign
                text: root.dateText
                color: root.mainColor
                font.pixelSize: Math.max(12, Math.round(container.effectiveDaySize * 0.23))
                font.weight: Font.Bold
                font.letterSpacing: 3.6
                font.features: { "tnum": 1 }
                style: Text.Outline; styleColor: "#88000000"
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.copyDateTime()
                }
            }

            Text {
                Layout.alignment: container.itemAlign
                text: root.copiedNotice ? "—  COPIADO AL PORTAPAPELES  —" : root.timeText
                color: root.mainColor
                font.pixelSize: Math.max(12, Math.round(container.effectiveDaySize * 0.22))
                font.weight: Font.Medium
                font.letterSpacing: 3.2
                font.features: { "tnum": 1 }
                style: Text.Outline; styleColor: "#88000000"
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.copyDateTime()
                }
            }

            Text {
                Layout.alignment: container.itemAlign
                visible: root.metaBottomText.length > 0
                text: root.metaBottomText
                color: root.mainColor
                opacity: root.weatherRefreshing ? 0.45 : 0.85
                font.pixelSize: Math.max(11, Math.round(container.effectiveDaySize * 0.175))
                font.weight: Font.DemiBold
                font.letterSpacing: 2.8
                font.features: { "tnum": 1 }
                style: Text.Outline; styleColor: "#88000000"
                Behavior on opacity { NumberAnimation { duration: 180 } }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.fetchWeather(); root.checkBattery(); }
                }
            }

            Item {
                Layout.alignment: container.itemAlign
                Layout.preferredWidth: 38
                Layout.preferredHeight: 12
                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    visible: root.showMusicPulse && root.isMusicPlaying
                    Repeater {
                        model: 5
                        delegate: Rectangle {
                            width: 3; height: 8; radius: 1.5
                            color: root.mainColor; opacity: 0.78
                            SequentialAnimation on height {
                                running: root.showMusicPulse && root.isMusicPlaying
                                loops: Animation.Infinite
                                NumberAnimation { to: 3 + (index % 3) * 3; duration: 280 + index * 70 }
                                NumberAnimation { to: 10 - (index % 2) * 3; duration: 280 + index * 70 }
                            }
                        }
                    }
                }
            }
        }
    }
}
