import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.mpris as Mpris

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
    readonly property bool useThemeColor: Plasmoid.configuration.useThemeColor !== undefined ? Plasmoid.configuration.useThemeColor : true
    readonly property color mainColor: useThemeColor ? Kirigami.Theme.textColor : (Plasmoid.configuration.textColor || "#FFFFFF")
    readonly property color mediaBarColor: useThemeColor ? Kirigami.Theme.highlightColor : mainColor
    readonly property string alignMode: Plasmoid.configuration.alignmentMode || "center"
    readonly property bool showWeather: Plasmoid.configuration.showWeather !== undefined ? Plasmoid.configuration.showWeather : true
    readonly property bool showCityName: Plasmoid.configuration.showCityName !== undefined ? Plasmoid.configuration.showCityName : true
    readonly property string cityName: Plasmoid.configuration.cityName || "Valledupar"
    readonly property bool showBattery: Plasmoid.configuration.showBattery !== undefined ? Plasmoid.configuration.showBattery : true
    readonly property bool alwaysShowEq: Plasmoid.configuration.alwaysShowEq || false
    readonly property bool showMusicPulse: Plasmoid.configuration.showMusicPulse !== undefined ? Plasmoid.configuration.showMusicPulse : true

    property string dayText: ""
    property string shortDayText: ""
    property string dayNumText: ""
    property string dateText: ""
    property string timeText: ""
    property string compactTimeText: ""
    property string weatherLine: ""
    property string batteryBadge: ""
    property bool weatherRefreshing: false
    property real beatPhase: 0.0

    property real cachedLat: NaN
    property real cachedLon: NaN
    property string cachedCityQuery: ""

    readonly property var daysEs: ["DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"]
    readonly property var shortDaysEs: ["DOM", "LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB"]
    readonly property var monthsEs: ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"]

    Mpris.Mpris2Model { id: mprisModel }
    readonly property var activePlayer: mprisModel.currentPlayer
    property bool fallbackPlaying: false

    readonly property bool isMusicPlaying: {
        if (activePlayer && activePlayer.playbackStatus === Mpris.PlaybackStatus.Playing) return true;
        if (mprisModel.playbackStatus === Mpris.PlaybackStatus.Playing) return true;
        return fallbackPlaying;
    }
    readonly property bool shouldShowEq: root.showMusicPulse && (root.isMusicPlaying || root.alwaysShowEq)
    readonly property real playbackRate: (activePlayer && activePlayer.rate) ? activePlayer.rate : 1.0

    Plasma5Support.DataSource {
        id: mediaFallbackSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            const out = (data["stdout"] || "").trim();
            root.fallbackPlaying = (out.indexOf("Playing") !== -1);
            disconnectSource(sourceName);
        }
    }

    Timer {
        interval: 1500
        running: root.showMusicPulse && !root.alwaysShowEq
        repeat: true
        triggeredOnStart: true
        onTriggered: mediaFallbackSource.connectSource("playerctl -a status 2>/dev/null")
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
        if (isMusicPlaying) {
            beatPhase = (beatPhase + 1.35 * playbackRate) % (Math.PI * 2);
        }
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
        readonly property int fixedW: root.showSeconds ? 210 : 184
        Layout.fillHeight: true
        Layout.minimumWidth: fixedW
        Layout.preferredWidth: fixedW
        Layout.maximumWidth: fixedW
        clip: true

        Text {
            anchors.centerIn: parent
            text: root.shortDayText + " " + root.dayNumText + "  •  " + root.compactTimeText
            color: root.mainColor
            font.pixelSize: Math.max(12, Math.round(compactBox.height * 0.35))
            font.weight: Font.DemiBold
            font.letterSpacing: 1.0
            font.features: { "tnum": 1 }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        id: container
        Layout.minimumWidth: root.inPanel ? 300 : 360
        Layout.minimumHeight: root.inPanel ? 360 : 170
        Layout.preferredWidth: root.inPanel ? 320 : 620
        Layout.preferredHeight: root.inPanel ? 380 : 245
        Layout.maximumWidth: root.inPanel ? 335 : 16777215
        clip: true

        property real renderedDayWidth: 280
        readonly property int effectiveDaySize: root.autoScale
            ? Math.max(30, Math.min(124, Math.round(Math.min(width / 9.2, height * 0.38))))
            : root.manualDaySize
        readonly property int itemAlign: root.alignMode === "left" ? Qt.AlignLeft : (root.alignMode === "right" ? Qt.AlignRight : Qt.AlignHCenter)

        onEffectiveDaySizeChanged: dayCanvas.requestPaint()
        onWidthChanged: dayCanvas.requestPaint()

        Item {
            id: modernCalendarView
            anchors.fill: parent
            anchors.margins: 16
            visible: root.inPanel

            property int viewYear: new Date().getFullYear()
            property int viewMonth: new Date().getMonth()
            property string selectedKey: ""
            property string selectedBadgeText: ""
            readonly property var fullMonthsEs: ["ENERO", "FEBRERO", "MARZO", "ABRIL", "MAYO", "JUNIO", "JULIO", "AGOSTO", "SEPTIEMBRE", "OCTUBRE", "NOVIEMBRE", "DICIEMBRE"]

            function updateSelectedBadge(year, month, day) {
                const now = new Date();
                const todayMid = new Date(now.getFullYear(), now.getMonth(), now.getDate());
                const targetMid = new Date(year, month, day);
                const diffDays = Math.round((targetMid - todayMid) / 86400000);
                const dowLabel = root.shortDaysEs[targetMid.getDay()];
                const dateLabel = String(day).padStart(2, "0") + " " + root.monthsEs[month] + " " + year;

                if (diffDays === 0) selectedBadgeText = "HOY  •  " + dateLabel;
                else if (diffDays === 1) selectedBadgeText = "MAÑANA  •  " + dowLabel + " " + dateLabel;
                else if (diffDays === -1) selectedBadgeText = "AYER  •  " + dowLabel + " " + dateLabel;
                else if (diffDays > 1) selectedBadgeText = "EN " + diffDays + " DÍAS  •  " + dowLabel + " " + dateLabel;
                else selectedBadgeText = "HACE " + Math.abs(diffDays) + " DÍAS  •  " + dowLabel + " " + dateLabel;
            }

            function prevMonth() {
                if (viewMonth === 0) { viewMonth = 11; viewYear -= 1; }
                else { viewMonth -= 1; }
            }

            function nextMonth() {
                if (viewMonth === 11) { viewMonth = 0; viewYear += 1; }
                else { viewMonth += 1; }
            }

            function goToday() {
                const now = new Date();
                viewYear = now.getFullYear();
                viewMonth = now.getMonth();
                selectedKey = "";
                selectedBadgeText = "";
            }

            readonly property var calendarCells: {
                const firstDay = new Date(viewYear, viewMonth, 1).getDay();
                const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
                const daysInPrev = new Date(viewYear, viewMonth, 0).getDate();
                const now = new Date();
                const isCurrentMonth = (now.getFullYear() === viewYear && now.getMonth() === viewMonth);
                const todayDate = now.getDate();

                let cells = [];
                for (let i = firstDay - 1; i >= 0; i--) {
                    const d = daysInPrev - i;
                    cells.push({ day: d, current: false, today: false, weekend: false, key: "p-" + d });
                }
                for (let d = 1; d <= daysInMonth; d++) {
                    const dow = new Date(viewYear, viewMonth, d).getDay();
                    cells.push({
                        day: d,
                        current: true,
                        today: isCurrentMonth && d === todayDate,
                        weekend: dow === 0 || dow === 6,
                        key: viewYear + "-" + viewMonth + "-" + d
                    });
                }
                let nextD = 1;
                while (cells.length < 42) {
                    cells.push({ day: nextD, current: false, today: false, weekend: false, key: "n-" + nextD });
                    nextD++;
                }
                return cells;
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 12
                    color: Qt.rgba(root.mediaBarColor.r, root.mediaBarColor.g, root.mediaBarColor.b, 0.10)
                    border.width: 1
                    border.color: Qt.rgba(root.mediaBarColor.r, root.mediaBarColor.g, root.mediaBarColor.b, 0.25)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12

                        Text {
                            text: root.compactTimeText
                            color: root.mediaBarColor
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            font.letterSpacing: 1.0
                            font.features: { "tnum": 1 }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: modernCalendarView.selectedBadgeText.length > 0 ? modernCalendarView.selectedBadgeText : (root.shortDayText + "  •  " + root.dateText)
                            color: Kirigami.Theme.textColor
                            opacity: 0.85
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1.2
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Row {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: modernCalendarView.fullMonthsEs[modernCalendarView.viewMonth]
                            color: Kirigami.Theme.textColor
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            font.letterSpacing: 1.8
                        }
                        Text {
                            anchors.baseline: parent.children[0].baseline
                            text: String(modernCalendarView.viewYear)
                            color: root.mediaBarColor
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1.5
                        }
                    }

                    Rectangle {
                        width: 48; height: 26; radius: 13
                        color: todayHover.containsMouse
                            ? Qt.rgba(root.mediaBarColor.r, root.mediaBarColor.g, root.mediaBarColor.b, 0.28)
                            : Qt.rgba(root.mediaBarColor.r, root.mediaBarColor.g, root.mediaBarColor.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(root.mediaBarColor.r, root.mediaBarColor.g, root.mediaBarColor.b, 0.45)
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Text {
                            anchors.centerIn: parent
                            text: "Hoy"
                            color: root.mediaBarColor
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            id: todayHover
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: modernCalendarView.goToday()
                        }
                    }

                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: prevHover.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                        Text { anchors.centerIn: parent; text: "‹"; color: Kirigami.Theme.textColor; font.pixelSize: 16; font.bold: true }
                        MouseArea { id: prevHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modernCalendarView.prevMonth() }
                    }

                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: nextHover.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                        Text { anchors.centerIn: parent; text: "›"; color: Kirigami.Theme.textColor; font.pixelSize: 16; font.bold: true }
                        MouseArea { id: nextHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modernCalendarView.nextMonth() }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    columnSpacing: 4
                    Repeater {
                        model: ["DOM", "LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB"]
                        delegate: Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 20
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: (index === 0 || index === 6) ? root.mediaBarColor : Kirigami.Theme.disabledTextColor
                                opacity: (index === 0 || index === 6) ? 0.9 : 0.75
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.letterSpacing: 1.1
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Qt.rgba(1, 1, 1, 0.08)
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 7
                    rowSpacing: 4
                    columnSpacing: 4

                    Repeater {
                        model: modernCalendarView.calendarCells
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            readonly property bool isSelected: modernCalendarView.selectedKey === modelData.key
                            color: modelData.today
                                ? root.mediaBarColor
                                : (isSelected
                                    ? Qt.rgba(root.mediaBarColor.r, root.mediaBarColor.g, root.mediaBarColor.b, 0.22)
                                    : (dayHover.containsMouse && modelData.current ? Qt.rgba(1, 1, 1, 0.08) : "transparent"))
                            border.width: (!modelData.today && isSelected) ? 1 : 0
                            border.color: root.mediaBarColor

                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.day
                                color: modelData.today
                                    ? "#0B0F19"
                                    : (modelData.current
                                        ? (modelData.weekend ? root.mediaBarColor : Kirigami.Theme.textColor)
                                        : Kirigami.Theme.disabledTextColor)
                                opacity: modelData.current ? 1.0 : 0.35
                                font.pixelSize: 12
                                font.weight: (modelData.today || isSelected) ? Font.Bold : Font.Medium
                                font.features: { "tnum": 1 }
                            }

                            MouseArea {
                                id: dayHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: modelData.current ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (modelData.current) {
                                        if (modernCalendarView.selectedKey === modelData.key) {
                                            modernCalendarView.selectedKey = "";
                                            modernCalendarView.selectedBadgeText = "";
                                        } else {
                                            modernCalendarView.selectedKey = modelData.key;
                                            modernCalendarView.updateSelectedBadge(modernCalendarView.viewYear, modernCalendarView.viewMonth, modelData.day);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.metaBottomText.length > 0
                    text: root.metaBottomText
                    color: Kirigami.Theme.disabledTextColor
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.6
                }
            }
        }

        ColumnLayout {
            visible: !root.inPanel
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: Math.max(6, Math.round(container.effectiveDaySize * 0.10))

            Item {
                Layout.alignment: container.itemAlign
                Layout.preferredWidth: container.renderedDayWidth
                Layout.preferredHeight: 18

                Timer {
                    interval: 110
                    running: root.shouldShowEq && !root.inPanel
                    repeat: true
                    onTriggered: root.beatPhase = (root.beatPhase + 0.55 * root.playbackRate) % (Math.PI * 2)
                }

                Row {
                    id: eqRow
                    anchors.centerIn: parent
                    height: parent.height
                    readonly property int barCount: 15
                    spacing: Math.max(6, Math.floor((container.renderedDayWidth - (barCount * 4)) / (barCount - 1)))
                    visible: root.shouldShowEq

                    Repeater {
                        model: eqRow.barCount
                        delegate: Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 4
                            radius: 2
                            color: root.mainColor
                            opacity: 0.90

                            readonly property real envelope: Math.sin((index / (eqRow.barCount - 1)) * Math.PI) * 0.78 + 0.22
                            readonly property real wave: Math.abs(Math.sin(root.beatPhase * 1.4 + index * 0.75)) * 0.65
                                                       + Math.abs(Math.cos(root.beatPhase * 0.9 - index * 1.15)) * 0.35
                            height: Math.max(4, Math.round((4 + wave * 14) * envelope))

                            Behavior on height {
                                NumberAnimation { duration: 105; easing.type: Easing.OutQuad }
                            }
                        }
                    }
                }
            }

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

                    container.renderedDayWidth = Math.max(180, totalW);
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
            }

            Text {
                Layout.alignment: container.itemAlign
                text: root.timeText
                color: root.mainColor
                font.pixelSize: Math.max(12, Math.round(container.effectiveDaySize * 0.22))
                font.weight: Font.Medium
                font.letterSpacing: 3.2
                font.features: { "tnum": 1 }
                style: Text.Outline; styleColor: "#88000000"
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
        }
    }
}
