pragma ComponentBehavior: Bound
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
    readonly property bool textShadow: Plasmoid.configuration.textShadow !== undefined ? Plasmoid.configuration.textShadow : true
    readonly property bool autoScale: Plasmoid.configuration.autoScale !== undefined ? Plasmoid.configuration.autoScale : true
    readonly property int manualDaySize: Plasmoid.configuration.dayScale || 68
    readonly property bool useThemeColor: Plasmoid.configuration.useThemeColor !== undefined ? Plasmoid.configuration.useThemeColor : true
    readonly property color mainColor: useThemeColor ? Kirigami.Theme.textColor : (Plasmoid.configuration.textColor || "#FFFFFF")
    readonly property color mediaBarColor: useThemeColor ? Kirigami.Theme.highlightColor : mainColor
    readonly property string alignMode: Plasmoid.configuration.alignmentMode || "center"
    readonly property bool weekStartsMonday: Plasmoid.configuration.weekStartsMonday !== undefined ? Plasmoid.configuration.weekStartsMonday : true
    readonly property bool showWeather: Plasmoid.configuration.showWeather !== undefined ? Plasmoid.configuration.showWeather : true
    readonly property bool showCityName: Plasmoid.configuration.showCityName !== undefined ? Plasmoid.configuration.showCityName : true
    readonly property string cityName: Plasmoid.configuration.cityName || "Valledupar"
    readonly property bool showBattery: Plasmoid.configuration.showBattery !== undefined ? Plasmoid.configuration.showBattery : true
    readonly property bool alwaysShowEq: Plasmoid.configuration.alwaysShowEq || false
    readonly property bool showMusicPulse: Plasmoid.configuration.showMusicPulse !== undefined ? Plasmoid.configuration.showMusicPulse : true
    readonly property bool showMediaInfo: Plasmoid.configuration.showMediaInfo !== undefined ? Plasmoid.configuration.showMediaInfo : true
    readonly property bool enablePlayerctlFallback: Plasmoid.configuration.enablePlayerctlFallback || false

    property string currentDateKey: ""
    property string dayText: ""
    property string shortDayText: ""
    property string dayNumText: ""
    property string dateText: ""
    property string timeText: ""
    property string compactTimeText: ""
    property string weatherLine: ""
    property string batteryBadge: ""
    property bool weatherRefreshing: false
    property int weatherRetryStep: 0
    property real beatPhase: 0.0

    property real cachedLat: NaN
    property real cachedLon: NaN
    property string cachedCityQuery: ""
    property string cachedDisplayCity: ""

    readonly property var daysEs: ["DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"]
    readonly property var shortDaysEs: ["DOM", "LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB"]
    readonly property var monthsEs: ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"]
    readonly property var retryBackoffsMs: [15000, 60000, 300000]

    Mpris.Mpris2Model { id: mprisModel }
    readonly property var activePlayer: mprisModel.currentPlayer
    property bool fallbackPlaying: false

    readonly property bool isMusicPlaying: {
        if (activePlayer && activePlayer.playbackStatus === Mpris.PlaybackStatus.Playing) return true;
        return enablePlayerctlFallback && fallbackPlaying;
    }
    readonly property bool shouldShowEq: root.showMusicPulse && (root.isMusicPlaying || root.alwaysShowEq)
    readonly property real playbackRate: (activePlayer && activePlayer.rate) ? activePlayer.rate : 1.0
    readonly property string mediaTrackLabel: {
        if (!activePlayer) return "";
        const track = (activePlayer.track || "").trim();
        const artist = (activePlayer.artist || "").trim();
        if (artist && track) return artist + " — " + track;
        return track || artist;
    }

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
        running: root.enablePlayerctlFallback && root.showMusicPulse && !root.alwaysShowEq
        repeat: true
        triggeredOnStart: true
        onTriggered: mediaFallbackSource.connectSource("playerctl -a status 2>/dev/null")
    }

    Plasma5Support.DataSource {
        id: pmSource
        engine: "powermanagement"
        connectedSources: root.showBattery ? ["Battery"] : []
        onDataChanged: root.refreshBattery()
        onSourceAdded: function(source) {
            if (source === "Battery" && root.showBattery) connectSource("Battery");
        }
    }

    function refreshBattery() {
        if (!showBattery) {
            batteryBadge = "";
            return;
        }
        const bat = pmSource.data["Battery"];
        if (!bat || !bat["Has Cumulative"]) {
            batteryBadge = "";
            return;
        }
        const pct = parseInt(bat["Percent"]);
        if (isNaN(pct)) {
            batteryBadge = "";
            return;
        }
        const state = bat["State"] || "";
        const prefix = (state === "Charging") ? "⚡ " : "";
        batteryBadge = prefix + "BAT " + pct + "%";
    }

    function weatherLabel(code, isDay) {
        if (code === 0) return (isDay === 0) ? "NOCHE DESPEJADA" : "DESPEJADO";
        if (code <= 3) return "NUBLADO";
        if (code <= 48) return "NIEBLA";
        if (code <= 67) return "LLUVIA";
        if (code <= 77) return "NIEVE";
        if (code <= 82) return "CHUBASCOS";
        return "TORMENTA";
    }

    function scheduleWeatherRetry() {
        if (!showWeather || weatherRetryStep >= retryBackoffsMs.length) return;
        weatherRetryTimer.interval = retryBackoffsMs[weatherRetryStep];
        weatherRetryStep += 1;
        weatherRetryTimer.restart();
    }

    function requestForecast(lat, lon, displayCity) {
        const wXhr = new XMLHttpRequest();
        wXhr.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon + "&current=temperature_2m,weather_code,is_day");
        wXhr.onreadystatechange = function() {
            if (wXhr.readyState === XMLHttpRequest.DONE) {
                weatherRefreshing = false;
                if (wXhr.status === 200) {
                    try {
                        const w = JSON.parse(wXhr.responseText);
                        if (w.current && w.current.temperature_2m !== undefined) {
                            const temp = Math.round(w.current.temperature_2m);
                            const code = w.current.weather_code !== undefined ? w.current.weather_code : 0;
                            const isDay = w.current.is_day !== undefined ? w.current.is_day : 1;
                            const base = temp + "°C " + weatherLabel(code, isDay);
                            const labelCity = (displayCity || cityName.trim()).toUpperCase();
                            weatherLine = showCityName ? (base + "  •  " + labelCity) : base;
                            weatherRetryStep = 0;
                            weatherRetryTimer.stop();
                            return;
                        }
                    } catch (e) {}
                }
                scheduleWeatherRetry();
            }
        };
        wXhr.send();
    }

    function fetchWeather() {
        const rawQuery = cityName.trim();
        if (!showWeather || !rawQuery) {
            weatherLine = "";
            weatherRefreshing = false;
            weatherRetryTimer.stop();
            return;
        }
        weatherRefreshing = true;
        const normalizedQuery = rawQuery.toLowerCase();
        if (!isNaN(cachedLat) && !isNaN(cachedLon) && cachedCityQuery === normalizedQuery) {
            requestForecast(cachedLat, cachedLon, cachedDisplayCity);
            return;
        }

        const parts = rawQuery.split(",");
        const searchName = parts[0].trim();
        const regionHint = parts.length > 1 ? parts.slice(1).join(" ").trim().toLowerCase() : "";
        if (!searchName) {
            weatherRefreshing = false;
            return;
        }

        const geoXhr = new XMLHttpRequest();
        geoXhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(searchName) + "&count=5&language=es");
        geoXhr.onreadystatechange = function() {
            if (geoXhr.readyState === XMLHttpRequest.DONE) {
                if (geoXhr.status === 200) {
                    try {
                        const g = JSON.parse(geoXhr.responseText);
                        if (g.results && g.results.length > 0) {
                            let match = g.results[0];
                            if (regionHint) {
                                for (let i = 0; i < g.results.length; i++) {
                                    const r = g.results[i];
                                    const haystack = [r.country || "", r.country_code || "", r.admin1 || ""].join(" ").toLowerCase();
                                    if (haystack.indexOf(regionHint) !== -1) {
                                        match = r;
                                        break;
                                    }
                                }
                            }
                            cachedLat = match.latitude;
                            cachedLon = match.longitude;
                            cachedCityQuery = normalizedQuery;
                            cachedDisplayCity = (match.name || searchName).toUpperCase();
                            requestForecast(cachedLat, cachedLon, cachedDisplayCity);
                            return;
                        }
                    } catch (e) {}
                }
                weatherRefreshing = false;
                scheduleWeatherRetry();
            }
        };
        geoXhr.send();
    }

    function updateClock() {
        const now = new Date();
        const newDateKey = now.getFullYear() + "-" + (now.getMonth() + 1) + "-" + now.getDate();
        const newDay = daysEs[now.getDay()];

        if (newDateKey !== currentDateKey || newDay !== dayText) {
            currentDateKey = newDateKey;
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

    Component.onCompleted: { updateClock(); fetchWeather(); refreshBattery(); }
    onCityNameChanged: { cachedLat = NaN; cachedLon = NaN; cachedDisplayCity = ""; weatherRetryStep = 0; fetchWeather(); }
    onShowWeatherChanged: { if (showWeather) { weatherRetryStep = 0; fetchWeather(); } else { weatherLine = ""; weatherRetryTimer.stop(); } }
    onShowCityNameChanged: fetchWeather()
    onShowBatteryChanged: refreshBattery()
    onStencilStyleChanged: dayCanvas.requestPaint()
    onTextShadowChanged: dayCanvas.requestPaint()
    onMainColorChanged: dayCanvas.requestPaint()
    onAlignModeChanged: dayCanvas.requestPaint()
    onEnablePlayerctlFallbackChanged: { if (!enablePlayerctlFallback) fallbackPlaying = false; }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.updateClock() }
    Timer { interval: 1800000; running: root.showWeather; repeat: true; onTriggered: root.fetchWeather() }
    Timer { id: weatherRetryTimer; running: false; repeat: false; onTriggered: root.fetchWeather() }

    compactRepresentation: Item {
        id: compactBox
        Layout.fillHeight: true
        Layout.minimumWidth: Math.max(120, Math.ceil(compactLabel.implicitWidth) + 18)
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        clip: true

        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            mainText: root.dayText + "  •  " + root.dateText
            subText: root.metaBottomText.length > 0
                ? (root.metaBottomText + "\nClick para abrir calendario")
                : "Click para abrir calendario"

            Text {
                id: compactLabel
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
            property int selectedYear: 0
            property int selectedMonth: 0
            property int selectedDay: 0
            property string selectedBadgeText: ""
            readonly property var fullMonthsEs: ["ENERO", "FEBRERO", "MARZO", "ABRIL", "MAYO", "JUNIO", "JULIO", "AGOSTO", "SEPTIEMBRE", "OCTUBRE", "NOVIEMBRE", "DICIEMBRE"]
            readonly property var headerDays: root.weekStartsMonday
                ? ["LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB", "DOM"]
                : ["DOM", "LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB"]

            readonly property bool isMediaLight: (root.mediaBarColor.r * 0.299 + root.mediaBarColor.g * 0.587 + root.mediaBarColor.b * 0.114) > 0.55
            readonly property color todayTextColor: isMediaLight ? "#0B0F19" : "#FFFFFF"
            readonly property color subtleTint: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.05)
            readonly property color subtleHoverTint: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.11)
            readonly property color subtleBorder: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.14)

            function updateSelectedBadge(year, month, day) {
                selectedYear = year;
                selectedMonth = month;
                selectedDay = day;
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

            Connections {
                target: root
                function onCurrentDateKeyChanged() {
                    if (modernCalendarView.selectedKey.length > 0) {
                        modernCalendarView.updateSelectedBadge(
                            modernCalendarView.selectedYear,
                            modernCalendarView.selectedMonth,
                            modernCalendarView.selectedDay
                        );
                    }
                }
            }

            readonly property var calendarCells: {
                const _dateDependency = root.currentDateKey;
                const rawFirst = new Date(viewYear, viewMonth, 1).getDay();
                const leadDays = root.weekStartsMonday ? ((rawFirst + 6) % 7) : rawFirst;
                const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
                const daysInPrev = new Date(viewYear, viewMonth, 0).getDate();
                const now = new Date();
                const isCurrentMonth = (now.getFullYear() === viewYear && now.getMonth() === viewMonth);
                const todayDate = now.getDate();

                let cells = [];
                for (let i = leadDays - 1; i >= 0; i--) {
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
                            id: monthHeading
                            text: modernCalendarView.fullMonthsEs[modernCalendarView.viewMonth]
                            color: Kirigami.Theme.textColor
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            font.letterSpacing: 1.8
                        }
                        Text {
                            anchors.baseline: monthHeading.baseline
                            text: String(modernCalendarView.viewYear)
                            color: root.mediaBarColor
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1.5
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 26
                        radius: 13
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
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: prevHover.containsMouse ? modernCalendarView.subtleHoverTint : modernCalendarView.subtleTint
                        border.width: 1
                        border.color: modernCalendarView.subtleBorder
                        Text { anchors.centerIn: parent; text: "‹"; color: Kirigami.Theme.textColor; font.pixelSize: 16; font.bold: true }
                        MouseArea { id: prevHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modernCalendarView.prevMonth() }
                    }

                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: nextHover.containsMouse ? modernCalendarView.subtleHoverTint : modernCalendarView.subtleTint
                        border.width: 1
                        border.color: modernCalendarView.subtleBorder
                        Text { anchors.centerIn: parent; text: "›"; color: Kirigami.Theme.textColor; font.pixelSize: 16; font.bold: true }
                        MouseArea { id: nextHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modernCalendarView.nextMonth() }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    columnSpacing: 4
                    Repeater {
                        model: modernCalendarView.headerDays
                        delegate: Item {
                            required property int index
                            required property string modelData
                            readonly property bool isWeekendHeader: root.weekStartsMonday ? (index >= 5) : (index === 0 || index === 6)
                            Layout.fillWidth: true
                            Layout.preferredHeight: 20
                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData
                                color: parent.isWeekendHeader ? root.mediaBarColor : Kirigami.Theme.disabledTextColor
                                opacity: parent.isWeekendHeader ? 0.9 : 0.75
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
                    color: modernCalendarView.subtleBorder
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
                            id: cellRect
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            readonly property bool isSelected: modernCalendarView.selectedKey === modelData.key
                            color: modelData.today
                                ? root.mediaBarColor
                                : (isSelected
                                    ? Qt.rgba(root.mediaBarColor.r, root.mediaBarColor.g, root.mediaBarColor.b, 0.22)
                                    : (dayHover.containsMouse && modelData.current ? modernCalendarView.subtleHoverTint : "transparent"))
                            border.width: (!modelData.today && isSelected) ? 1 : 0
                            border.color: root.mediaBarColor

                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: cellRect.modelData.day
                                color: cellRect.modelData.today
                                    ? modernCalendarView.todayTextColor
                                    : (cellRect.modelData.current
                                        ? (cellRect.modelData.weekend ? root.mediaBarColor : Kirigami.Theme.textColor)
                                        : Kirigami.Theme.disabledTextColor)
                                opacity: cellRect.modelData.current ? 1.0 : 0.35
                                font.pixelSize: 12
                                font.weight: (cellRect.modelData.today || cellRect.isSelected) ? Font.Bold : Font.Medium
                                font.features: { "tnum": 1 }
                            }

                            MouseArea {
                                id: dayHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: cellRect.modelData.current ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (cellRect.modelData.current) {
                                        if (modernCalendarView.selectedKey === cellRect.modelData.key) {
                                            modernCalendarView.selectedKey = "";
                                            modernCalendarView.selectedBadgeText = "";
                                        } else {
                                            modernCalendarView.selectedKey = cellRect.modelData.key;
                                            modernCalendarView.updateSelectedBadge(modernCalendarView.viewYear, modernCalendarView.viewMonth, cellRect.modelData.day);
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
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.weatherRetryStep = 0;
                            root.fetchWeather();
                            root.refreshBattery();
                        }
                    }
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
                    running: root.shouldShowEq && !root.inPanel && (root.isMusicPlaying || root.alwaysShowEq)
                    repeat: true
                    onTriggered: {
                        const step = root.isMusicPlaying ? (0.55 * root.playbackRate) : 0.18;
                        root.beatPhase = (root.beatPhase + step) % (Math.PI * 2);
                    }
                }

                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    enabled: root.shouldShowEq && root.showMediaInfo
                    mainText: root.mediaTrackLabel.length > 0 ? root.mediaTrackLabel : "Reproductor multimedia"
                    subText: (root.activePlayer && root.activePlayer.canControl) ? "Click para reproducir / pausar" : ""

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
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                width: 4
                                radius: 2
                                color: root.mainColor
                                opacity: root.isMusicPlaying ? 0.90 : 0.45

                                readonly property real envelope: Math.sin((index / (eqRow.barCount - 1)) * Math.PI) * 0.78 + 0.22
                                readonly property real wave: root.isMusicPlaying
                                    ? (Math.abs(Math.sin(root.beatPhase * 1.4 + index * 0.75)) * 0.65
                                       + Math.abs(Math.cos(root.beatPhase * 0.9 - index * 1.15)) * 0.35)
                                    : (Math.abs(Math.sin(root.beatPhase + index * 0.45)) * 0.25)
                                height: Math.max(4, Math.round((4 + wave * 14) * envelope))

                                Behavior on height {
                                    NumberAnimation { duration: 105; easing.type: Easing.OutQuad }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.shouldShowEq && root.showMediaInfo && !!root.activePlayer && root.activePlayer.canControl
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (root.activePlayer && root.activePlayer.canControl) {
                                root.activePlayer.PlayPause();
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

                onHeightChanged: requestPaint()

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
                    if (root.textShadow) {
                        ctx.shadowColor = "rgba(0, 0, 0, 0.52)";
                        ctx.shadowBlur = Math.max(6, fSize * 0.14);
                        ctx.shadowOffsetY = 3;
                    } else {
                        ctx.shadowColor = "transparent";
                        ctx.shadowBlur = 0;
                        ctx.shadowOffsetY = 0;
                    }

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
                style: root.textShadow ? Text.Outline : Text.Normal
                styleColor: "#88000000"
            }

            Text {
                Layout.alignment: container.itemAlign
                text: root.timeText
                color: root.mainColor
                font.pixelSize: Math.max(12, Math.round(container.effectiveDaySize * 0.22))
                font.weight: Font.Medium
                font.letterSpacing: 3.2
                font.features: { "tnum": 1 }
                style: root.textShadow ? Text.Outline : Text.Normal
                styleColor: "#88000000"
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
                style: root.textShadow ? Text.Outline : Text.Normal
                styleColor: "#88000000"
                Behavior on opacity { NumberAnimation { duration: 180 } }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.weatherRetryStep = 0;
                        root.fetchWeather();
                        root.refreshBattery();
                    }
                }
            }
        }
    }
}
