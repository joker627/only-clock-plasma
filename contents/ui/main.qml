import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.notification
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    readonly property bool use24Hour: Plasmoid.configuration.use24Hour || false
    readonly property bool showSeconds: Plasmoid.configuration.showSeconds || false
    readonly property bool stencilStyle: Plasmoid.configuration.stencilStyle !== undefined ? Plasmoid.configuration.stencilStyle : true
    readonly property bool autoScale: Plasmoid.configuration.autoScale !== undefined ? Plasmoid.configuration.autoScale : true
    readonly property int manualDaySize: Plasmoid.configuration.dayScale || 68
    readonly property color mainColor: Plasmoid.configuration.textColor || "#FFFFFF"
    readonly property string alignMode: Plasmoid.configuration.alignmentMode || "center"
    readonly property bool showWeather: Plasmoid.configuration.showWeather !== undefined ? Plasmoid.configuration.showWeather : true
    readonly property string cityName: Plasmoid.configuration.cityName || "Valledupar"
    readonly property int pomoMinutes: Plasmoid.configuration.pomodoroMinutes || 25
    readonly property bool showMusicPulse: Plasmoid.configuration.showMusicPulse !== undefined ? Plasmoid.configuration.showMusicPulse : true

    property string dayText: ""
    property string dateText: ""
    property string timeText: ""
    property string weatherBadge: ""
    property real cachedLat: NaN
    property real cachedLon: NaN
    property string cachedCityQuery: ""

    property bool pomoActive: false
    property bool pomoRunning: false
    property int pomoRemainingSec: 1500

    readonly property var daysEs: ["DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"]
    readonly property var monthsEs: ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"]

    Mpris.Mpris2Model { id: mprisModel }
    readonly property bool isMusicPlaying: mprisModel.currentPlayer && mprisModel.currentPlayer.playbackStatus === Mpris.PlaybackStatus.Playing

    Notification {
        id: pomoNotify
        componentName: "plasma_workspace"
        eventId: "notification"
        title: "Only Clock ES — Pomodoro"
        text: "¡Sesión de enfoque completada!"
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
            if (wXhr.readyState === XMLHttpRequest.DONE && wXhr.status === 200) {
                try {
                    const w = JSON.parse(wXhr.responseText);
                    if (w.current_weather) {
                        weatherBadge = "  •  " + Math.round(w.current_weather.temperature) + "°C " + weatherLabel(w.current_weather.weathercode);
                        updateClock();
                    }
                } catch (e) {}
            }
        };
        wXhr.send();
    }

    function fetchWeather() {
        const q = cityName.trim();
        if (!showWeather || !q) { weatherBadge = ""; return; }
        if (!isNaN(cachedLat) && !isNaN(cachedLon) && cachedCityQuery === q.toLowerCase()) {
            requestForecast(cachedLat, cachedLon);
            return;
        }
        const geoXhr = new XMLHttpRequest();
        geoXhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(q) + "&count=1&language=es");
        geoXhr.onreadystatechange = function() {
            if (geoXhr.readyState === XMLHttpRequest.DONE && geoXhr.status === 200) {
                try {
                    const g = JSON.parse(geoXhr.responseText);
                    if (g.results && g.results.length > 0) {
                        cachedLat = g.results[0].latitude;
                        cachedLon = g.results[0].longitude;
                        cachedCityQuery = q.toLowerCase();
                        requestForecast(cachedLat, cachedLon);
                    }
                } catch (e) {}
            }
        };
        geoXhr.send();
    }

    function togglePomodoro() {
        if (!pomoActive) { pomoActive = true; pomoRunning = true; pomoRemainingSec = pomoMinutes * 60; }
        else { pomoRunning = !pomoRunning; }
        updateClock();
    }

    function resetPomodoro() {
        pomoActive = false; pomoRunning = false; pomoRemainingSec = pomoMinutes * 60; updateClock();
    }

    function updateClock() {
        const now = new Date();
        const newDay = daysEs[now.getDay()];
        if (newDay !== dayText) { dayText = newDay; dayCanvas.requestPaint(); }
        dateText = String(now.getDate()).padStart(2, "0") + " " + monthsEs[now.getMonth()] + " " + now.getFullYear() + (showWeather ? weatherBadge : "");
        if (pomoActive) {
            if (pomoRunning && pomoRemainingSec > 0) {
                pomoRemainingSec -= 1;
                if (pomoRemainingSec === 0) { pomoRunning = false; pomoNotify.sendEvent(); }
            }
            const pm = String(Math.floor(pomoRemainingSec / 60)).padStart(2, "0");
            const ps = String(pomoRemainingSec % 60).padStart(2, "0");
            timeText = pomoRemainingSec === 0 ? "—  ¡TIEMPO COMPLETADO!  —" : ("—  POMODORO " + pm + ":" + ps + (pomoRunning ? "" : " (PAUSA)") + "  —");
            return;
        }
        let h = now.getHours();
        const m = String(now.getMinutes()).padStart(2, "0");
        const s = String(now.getSeconds()).padStart(2, "0");
        if (use24Hour) {
            timeText = "—  " + String(h).padStart(2, "0") + ":" + m + (showSeconds ? ":" + s : "") + "  —";
        } else {
            const ampm = h >= 12 ? "PM" : "AM";
            h = h % 12; if (h === 0) h = 12;
            timeText = "—  " + String(h).padStart(2, "0") + ":" + m + (showSeconds ? ":" + s : "") + " " + ampm + "  —";
        }
    }
    Component.onCompleted: { updateClock(); fetchWeather(); }
    onCityNameChanged: { cachedLat = NaN; cachedLon = NaN; fetchWeather(); }
    onShowWeatherChanged: { if (showWeather) fetchWeather(); else weatherBadge = ""; updateClock(); }
    onStencilStyleChanged: dayCanvas.requestPaint()
    onMainColorChanged: dayCanvas.requestPaint()

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.updateClock() }
    Timer { interval: 1800000; running: root.showWeather; repeat: true; onTriggered: root.fetchWeather() }

    fullRepresentation: Item {
        id: container
        Layout.minimumWidth: 360; Layout.minimumHeight: 160
        Layout.preferredWidth: 620; Layout.preferredHeight: 230
        clip: true

        readonly property int effectiveDaySize: root.autoScale
            ? Math.max(30, Math.min(124, Math.round(Math.min(width / 9.2, height * 0.40))))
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
            spacing: Math.max(6, Math.round(container.effectiveDaySize * 0.11))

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
                        ctx.font = "800 " + fSize + "px "Noto Sans", "Inter", sans-serif";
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
                    ctx.lineJoin = "miter";

                    let x = startX;
                    for (let i = 0; i < chars.length; i++) {
                        const ch = chars[i];
                        const w = getAdvance(ch);
                        const r = x + w;
                        const cx = x + w * 0.5;
                        const inset = strokeW * 0.5;

                        ctx.beginPath();
                        if (ch === "D") {
                            // Arco derecho puro sin asta vertical izquierda
                            const rad = glyphH * 0.5 - inset;
                            ctx.moveTo(x + w * 0.25, top + inset);
                            ctx.lineTo(x + w * 0.45, top + inset);
                            ctx.arc(x + w * 0.45, midY, rad, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(x + w * 0.18, bot - inset);
                        } else if (ch === "O") {
                            // Óvalo geométrico abierto en corte superior izquierdo
                            const rad = glyphH * 0.5 - inset;
                            ctx.arc(cx, midY, rad, -Math.PI * 0.35, Math.PI * 1.38, false);
                        } else if (ch === "M") {
                            // Asta izquierda + V central (sin asta derecha)
                            ctx.moveTo(x + inset, bot);
                            ctx.lineTo(x + inset, top + inset);
                            ctx.lineTo(cx, midY + strokeW * 0.4);
                            ctx.lineTo(r - inset, top);
                        } else if (ch === "I" || ch === "Í") {
                            ctx.moveTo(cx, top);
                            ctx.lineTo(cx, bot);
                            if (ch === "Í") {
                                ctx.moveTo(cx - strokeW * 0.3, top - strokeW * 1.1);
                                ctx.lineTo(cx + strokeW * 0.8, top - strokeW * 1.8);
                            }
                        } else if (ch === "N") {
                            // Diagonal + asta derecha (sin asta izquierda)
                            ctx.moveTo(x + inset, top + inset * 0.4);
                            ctx.lineTo(r - inset, bot - inset * 0.4);
                            ctx.lineTo(r - inset, top);
                        } else if (ch === "G") {
                            const rad = glyphH * 0.5 - inset;
                            ctx.arc(cx, midY, rad, -Math.PI * 0.22, Math.PI * 0.42, true);
                            ctx.moveTo(cx + rad * 0.25, midY + strokeW * 0.2);
                            ctx.lineTo(r - inset, midY + strokeW * 0.2);
                            ctx.lineTo(r - inset, bot);
                        } else if (ch === "L") {
                            // Asta vertical + barra inferior separada
                            ctx.moveTo(x + inset, top);
                            ctx.lineTo(x + inset, bot - inset);
                            ctx.moveTo(x + strokeW * 1.45, bot - inset);
                            ctx.lineTo(r, bot - inset);
                        } else if (ch === "U") {
                            // Asta izquierda + curva inferior sin subir del todo a la derecha
                            const rad = (w - strokeW) * 0.5;
                            ctx.moveTo(x + inset, top);
                            ctx.lineTo(x + inset, bot - rad - inset);
                            ctx.arc(cx, bot - rad - inset, rad, Math.PI, 0.15, true);
                        } else if (ch === "E" || ch === "É") {
                            // Tres barras horizontales flotantes (sin asta vertical)
                            ctx.moveTo(x, top + inset);
                            ctx.lineTo(r, top + inset);
                            ctx.moveTo(x + strokeW * 0.4, midY);
                            ctx.lineTo(r - strokeW * 0.3, midY);
                            ctx.moveTo(x, bot - inset);
                            ctx.lineTo(r, bot - inset);
                            if (ch === "É") {
                                ctx.moveTo(cx - strokeW * 0.2, top - strokeW * 0.9);
                                ctx.lineTo(cx + strokeW * 0.9, top - strokeW * 1.6);
                            }
                        } else if (ch === "S") {
                            // Curva S futurista partida en centro
                            const rArc = (glyphH * 0.25) - inset * 0.3;
                            ctx.moveTo(r - inset, top + rArc + inset);
                            ctx.arc(cx, top + rArc + inset, rArc, 0, Math.PI * 1.35, true);
                            ctx.moveTo(x + inset, bot - rArc - inset);
                            ctx.arc(cx, bot - rArc - inset, rArc, Math.PI, Math.PI * 0.35, true);
                        } else if (ch === "A" || ch === "Á") {
                            // V invertida + segmento inferior derecho
                            ctx.moveTo(x + inset, bot);
                            ctx.lineTo(cx, top + inset);
                            ctx.lineTo(r - inset, bot);
                            ctx.moveTo(cx + strokeW * 0.1, bot - inset * 2.1);
                            ctx.lineTo(r - strokeW * 0.9, bot - inset * 2.1);
                            if (ch === "Á") {
                                ctx.moveTo(cx - strokeW * 0.2, top - strokeW * 0.9);
                                ctx.lineTo(cx + strokeW * 0.9, top - strokeW * 1.6);
                            }
                        } else if (ch === "R") {
                            // Curva superior + diagonal inferior (sin asta izquierda)
                            const rArc = glyphH * 0.26 - inset * 0.4;
                            ctx.moveTo(x + w * 0.2, top + inset);
                            ctx.lineTo(cx, top + inset);
                            ctx.arc(cx, top + rArc + inset, rArc, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(x + w * 0.35, midY);
                            ctx.moveTo(cx + strokeW * 0.2, midY + inset * 0.5);
                            ctx.lineTo(r - inset, bot);
                        } else if (ch === "T") {
                            // Barra superior + asta vertical separada
                            ctx.moveTo(x, top + inset);
                            ctx.lineTo(r, top + inset);
                            ctx.moveTo(cx, top + strokeW * 1.45);
                            ctx.lineTo(cx, bot);
                        } else if (ch === "C") {
                            const rad = glyphH * 0.5 - inset;
                            ctx.arc(cx + strokeW * 0.3, midY, rad, -Math.PI * 0.28, Math.PI * 0.28, true);
                        } else if (ch === "J") {
                            const rad = (w - strokeW) * 0.48;
                            ctx.moveTo(r - inset, top);
                            ctx.lineTo(r - inset, bot - rad - inset);
                            ctx.arc(r - inset - rad, bot - rad - inset, rad, 0, Math.PI * 0.85, false);
                        } else if (ch === "V") {
                            // Diagonal izquierda + asta derecha separada
                            ctx.moveTo(x + inset, top);
                            ctx.lineTo(cx, bot - inset);
                            ctx.moveTo(r - inset, top);
                            ctx.lineTo(cx + strokeW * 0.65, midY + strokeW * 0.6);
                        } else if (ch === "B") {
                            const r1 = glyphH * 0.24 - inset * 0.3;
                            ctx.moveTo(x + w * 0.2, top + inset);
                            ctx.arc(cx, top + r1 + inset, r1, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.moveTo(x + w * 0.2, midY);
                            ctx.arc(cx, midY + r1, r1, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(x + w * 0.2, bot - inset);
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
            }

            Text {
                Layout.alignment: container.itemAlign
                text: root.timeText
                color: root.pomoActive ? (root.pomoRemainingSec === 0 ? "#F43F5E" : "#38BDF8") : root.mainColor
                font.pixelSize: Math.max(12, Math.round(container.effectiveDaySize * 0.22))
                font.weight: Font.Medium
                font.letterSpacing: 3.2
                font.features: { "tnum": 1 }
                style: Text.Outline; styleColor: "#88000000"

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton || mouse.modifiers & Qt.ShiftModifier) root.resetPomodoro();
                        else root.togglePomodoro();
                    }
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
