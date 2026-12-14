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
    property string cfg_textColor: "#FFFFFF"
    property string cfg_alignmentMode: "center"
    property alias cfg_showWeather: weatherCheck.checked
    property alias cfg_showCityName: showCityCheck.checked
    property alias cfg_cityName: cityField.text
    property alias cfg_showBattery: batteryCheck.checked
    property alias cfg_showMusicPulse: pulseCheck.checked
    property alias cfg_alwaysShowEq: alwaysEqCheck.checked
    property alias cfg_mediaUseAccent: mediaAccentCheck.checked
    property string cfg_mediaColor: "#38BDF8"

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
        QQC2.CheckBox { id: mediaAccentCheck; enabled: pulseCheck.checked; Kirigami.FormData.label: "Color barra:"; text: "Usar color de acento del sistema" }
        RowLayout {
            enabled: pulseCheck.checked && !mediaAccentCheck.checked
            Kirigami.FormData.label: "Tono barra:"
            QQC2.TextField { id: mediaColorField; implicitWidth: 100; text: cfg_mediaColor; onTextEdited: cfg_mediaColor = text }
            Repeater {
                model: ["#38BDF8", "#34D399", "#A855F7", "#F43F5E", "#FFFFFF"]
                delegate: QQC2.ToolButton {
                    implicitWidth: 26; implicitHeight: 26
                    background: Rectangle { radius: 13; color: modelData; border.width: 1; border.color: "#64748B" }
                    onClicked: cfg_mediaColor = modelData
                }
            }
        }
        RowLayout {
            Kirigami.FormData.label: "Color texto:"
            QQC2.TextField { id: colorField; implicitWidth: 100; text: cfg_textColor; onTextEdited: cfg_textColor = text }
            Repeater {
                model: ["#FFFFFF", "#38BDF8", "#A855F7", "#34D399", "#F43F5E"]
                delegate: QQC2.ToolButton {
                    implicitWidth: 26; implicitHeight: 26
                    background: Rectangle { radius: 13; color: modelData; border.width: 1; border.color: "#64748B" }
                    onClicked: cfg_textColor = modelData
                }
            }
        }
    }
}
