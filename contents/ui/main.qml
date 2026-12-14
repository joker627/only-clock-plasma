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
    property bool pomoActive: false
    property bool pomoRunning: false
    property int pomoRemainingSec: 1500
    readonly property var daysEs: ["DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"]
    readonly property var monthsEs: ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"]
    Mpris.Mpris2Model { id: mprisModel }
    readonly property bool isMusicPlaying: mprisModel.currentPlayer && mprisModel.currentPlayer.playbackStatus === Mpris.PlaybackStatus.Playing
    Notification { id: pomoNotify; componentName: "plasma_workspace"; eventId: "notification"; title: "Only Clock ES — Pomodoro"; text: "¡Sesión de enfoque completada!" }
    function weatherLabel(code) {
        if (code === 0) return "DESPEJADO";
        if (code <= 3) return "NUBLADO";
        if (code <= 48) return "NIEBLA";
        if (code <= 67) return "LLUVIA";
        if (code <= 77) return "NIEVE";
        if (code <= 82) return "CHUBASCOS";
        return "TORMENTA";
    }
    function fetchWeather() {
        if (!showWeather || !cityName.trim()) { weatherBadge = ""; return; }
        const geoXhr = new XMLHttpRequest();
        geoXhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(cityName.trim()) + "&count=1&language=es");
        geoXhr.onreadystatechange = function() {
            if (geoXhr.readyState === XMLHttpRequest.DONE && geoXhr.status === 200) {
                try {
                    const g = JSON.parse(geoXhr.responseText);
                    if (g.results && g.results.length > 0) {
                        const wXhr = new XMLHttpRequest();
                        wXhr.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + g.results[0].latitude + "&longitude=" + g.results[0].longitude + "&current_weather=true");
                        wXhr.onreadystatechange = function() {
                            if (wXhr.readyState === XMLHttpRequest.DONE && wXhr.status === 200) {
                                try {
                                    const w = JSON.parse(wXhr.responseText);
                                    if (w.current_weather) { weatherBadge = "  •  " + Math.round(w.current_weather.temperature) + "°C " + weatherLabel(w.current_weather.weathercode); }
                                } catch (e) {}
                            }
                        };
                        wXhr.send();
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
    function resetPomodoro() { pomoActive = false; pomoRunning = false; pomoRemainingSec = pomoMinutes * 60; updateClock(); }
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
            timeText = pomoRemainingSec === 0 ? "-  ¡TIEMPO COMPLETADO!  -" : ("-  POMODORO " + pm + ":" + ps + (pomoRunning ? "" : " (PAUSA)") + "  -");
            return;
        }
        let h = now.getHours();
        const m = String(now.getMinutes()).padStart(2, "0");
        const s = String(now.getSeconds()).padStart(2, "0");
        if (use24Hour) { timeText = "-  " + String(h).padStart(2, "0") + ":" + m + (showSeconds ? ":" + s : "") + "  -"; }
        else { const ampm = h >= 12 ? "PM" : "AM"; h = h % 12; if (h === 0) h = 12; timeText = "-  " + String(h).padStart(2, "0") + ":" + m + (showSeconds ? ":" + s : "") + " " + ampm + "  -"; }
    }
    Component.onCompleted: { updateClock(); fetchWeather(); }
    onCityNameChanged: fetchWeather()
    onShowWeatherChanged: { if (showWeather) fetchWeather(); else weatherBadge = ""; updateClock(); }
    onStencilStyleChanged: dayCanvas.requestPaint()
    onMainColorChanged: dayCanvas.requestPaint()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.updateClock() }
    Timer { interval: 1800000; running: root.showWeather; repeat: true; onTriggered: root.fetchWeather() }
    fullRepresentation: Item {
        id: container
        Layout.minimumWidth: 340; Layout.minimumHeight: 150
        Layout.preferredWidth: 580; Layout.preferredHeight: 220
        readonly property int effectiveDaySize: root.autoScale ? Math.max(32, Math.min(130, Math.round(Math.min(width / 8.2, height * 0.42)))) : root.manualDaySize
        readonly property int itemAlign: root.alignMode === "left" ? Qt.AlignLeft : (root.alignMode === "right" ? Qt.AlignRight : Qt.AlignHCenter)
        onEffectiveDaySizeChanged: dayCanvas.requestPaint()
        ColumnLayout {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: root.alignMode === "left" ? parent.left : undefined
            anchors.right: root.alignMode === "right" ? parent.right : undefined
            anchors.horizontalCenter: root.alignMode === "center" ? parent.horizontalCenter : undefined
            spacing: Math.max(6, Math.round(container.effectiveDaySize * 0.11))
            Canvas {
                id: dayCanvas
                Layout.alignment: container.itemAlign
                Layout.preferredWidth: Math.max(320, root.dayText.length * container.effectiveDaySize * 0.94)
                Layout.preferredHeight: container.effectiveDaySize * 1.25
                onPaint: {
                    const ctx = getContext("2d"); ctx.clearRect(0, 0, width, height);
                    if (!root.dayText) return;
                    const fSize = container.effectiveDaySize; ctx.save();
                    ctx.font = "700 " + fSize + "px \"Noto Sans\", \"Inter\", sans-serif";
                    ctx.textAlign = "center"; ctx.textBaseline = "middle";
                    ctx.shadowColor = "rgba(0, 0, 0, 0.65)"; ctx.shadowBlur = 12; ctx.shadowOffsetY = 3;
                    ctx.fillStyle = root.mainColor.toString();
                    const chars = root.dayText.split(""); const step = fSize * 0.88;
                    const startX = (width - (chars.length - 1) * step) / 2; const cy = height / 2;
                    for (let i = 0; i < chars.length; i++) { ctx.fillText(chars[i], startX + i * step, cy); }
                    if (root.stencilStyle) {
                        ctx.shadowColor = "transparent"; ctx.globalCompositeOperation = "destination-out";
                        ctx.lineWidth = Math.max(2.2, fSize * 0.055); ctx.strokeStyle = "rgba(0,0,0,1)";
                        for (let i = 0; i < chars.length; i++) {
                            const cx = startX + i * step; ctx.beginPath();
                            if (i % 2 === 0) { ctx.moveTo(cx - step * 0.35, cy - fSize * 0.45); ctx.lineTo(cx + step * 0.35, cy + fSize * 0.45); }
                            else { ctx.moveTo(cx + step * 0.35, cy - fSize * 0.45); ctx.lineTo(cx - step * 0.35, cy + fSize * 0.45); }
                            ctx.stroke();
                        }
                    }
                    ctx.restore();
                }
            }
            Text {
                Layout.alignment: container.itemAlign
                text: root.dateText; color: root.mainColor
                font.pixelSize: Math.max(12, Math.round(container.effectiveDaySize * 0.24))
                font.weight: Font.Bold; font.letterSpacing: 3.8
                style: Text.Outline; styleColor: "#88000000"
            }
            Text {
                Layout.alignment: container.itemAlign
                text: root.timeText
                color: root.pomoActive ? (root.pomoRemainingSec === 0 ? "#F43F5E" : "#38BDF8") : root.mainColor
                font.pixelSize: Math.max(12, Math.round(container.effectiveDaySize * 0.23))
                font.weight: Font.Medium; font.letterSpacing: 3.4
                style: Text.Outline; styleColor: "#88000000"
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) { if (mouse.button === Qt.RightButton || mouse.modifiers & Qt.ShiftModifier) root.resetPomodoro(); else root.togglePomodoro(); }
                }
            }
            Row {
                Layout.alignment: container.itemAlign
                spacing: 5; visible: root.showMusicPulse && root.isMusicPlaying
                Repeater {
                    model: 5
                    delegate: Rectangle {
                        width: 3; height: 8; radius: 1.5; color: root.mainColor; opacity: 0.75
                        SequentialAnimation on height {
                            running: root.showMusicPulse && root.isMusicPlaying; loops: Animation.Infinite
                            NumberAnimation { to: 3 + (index % 3) * 3; duration: 280 + index * 70 }
                            NumberAnimation { to: 10 - (index % 2) * 3; duration: 280 + index * 70 }
                        }
                    }
                }
            }
        }
    }
}
