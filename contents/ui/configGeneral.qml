import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_use24Hour: hour24Check.checked
    property alias cfg_showSeconds: secCheck.checked
    property alias cfg_stencilStyle: stencilCheck.checked
    property alias cfg_autoScale: autoScaleCheck.checked
    property int cfg_dayScale: 68
    property alias cfg_useThemeColor: themeColorCheck.checked
    property alias cfg_textColor: colorField.text
    property string cfg_alignmentMode: "center"
    property alias cfg_showWeather: weatherCheck.checked
    property alias cfg_showCityName: showCityCheck.checked
    property alias cfg_cityName: cityField.text
    property alias cfg_showBattery: batteryCheck.checked
    property alias cfg_showMusicPulse: pulseCheck.checked
    property alias cfg_alwaysShowEq: alwaysEqCheck.checked

    Kirigami.FormLayout {
        QQC2.ComboBox {
            Kirigami.FormData.label: "Alineación:"
            model: ["Centro", "Izquierda", "Derecha"]
            currentIndex: cfg_alignmentMode === "left" ? 1 : (cfg_alignmentMode === "right" ? 2 : 0)
            onActivated: cfg_alignmentMode = currentIndex === 1 ? "left" : (currentIndex === 2 ? "right" : "center")
        }
        QQC2.CheckBox { id: stencilCheck; Kirigami.FormData.label: "Tipografía:"; text: "Cortes geométricos estilo Anurati" }
        QQC2.CheckBox { id: autoScaleCheck; Kirigami.FormData.label: "Escalado:"; text: "Ajustar tamaño automáticamente al estirar" }
        QQC2.SpinBox {
            id: sizeSpin
            enabled: !autoScaleCheck.checked
            Kirigami.FormData.label: "Tamaño manual (px):"
            from: 32; to: 140; stepSize: 4
            value: cfg_dayScale
            onValueModified: cfg_dayScale = value
        }
        QQC2.CheckBox { id: hour24Check; Kirigami.FormData.label: "Formato:"; text: "Usar 24 horas" }
        QQC2.CheckBox { id: secCheck; Kirigami.FormData.label: "Segundos:"; text: "Mostrar segundos" }
        QQC2.CheckBox { id: weatherCheck; Kirigami.FormData.label: "Clima:"; text: "Mostrar clima debajo de la hora" }
        QQC2.CheckBox { id: showCityCheck; enabled: weatherCheck.checked; Kirigami.FormData.label: "Ubicación:"; text: "Mostrar nombre de la ciudad" }
        QQC2.TextField { id: cityField; enabled: weatherCheck.checked; Kirigami.FormData.label: "Ciudad (Open-Meteo):"; placeholderText: "Valledupar" }
        QQC2.CheckBox { id: batteryCheck; Kirigami.FormData.label: "Batería:"; text: "Mostrar porcentaje (solo si hay batería)" }
        QQC2.CheckBox { id: pulseCheck; Kirigami.FormData.label: "Música:"; text: "Mostrar ecualizador encima del día" }
        QQC2.CheckBox { id: alwaysEqCheck; enabled: pulseCheck.checked; Kirigami.FormData.label: "Modo barra:"; text: "Mantener visible siempre (también sin música)" }
        QQC2.CheckBox { id: themeColorCheck; Kirigami.FormData.label: "Color:"; text: "Adaptar automáticamente al tema / fondo" }
        RowLayout {
            Kirigami.FormData.label: "Color único:"
            opacity: themeColorCheck.checked ? 0.55 : 1.0
            QQC2.TextField {
                id: colorField
                implicitWidth: 96
                onTextEdited: themeColorCheck.checked = false
            }
            Repeater {
                model: ["#FFFFFF", "#0F172A", "#38BDF8", "#A855F7", "#34D399", "#F43F5E", "#FBBF24"]
                delegate: Rectangle {
                    width: 24; height: 24; radius: 12
                    color: modelData
                    border.width: colorField.text.toUpperCase() === modelData ? 2 : 1
                    border.color: colorField.text.toUpperCase() === modelData ? Kirigami.Theme.highlightColor : "#64748B"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            themeColorCheck.checked = false;
                            colorField.text = modelData;
                        }
                    }
                }
            }
        }
    }
}
