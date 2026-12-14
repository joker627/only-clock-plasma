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
    property alias cfg_dayScale: sizeSpin.value
    property alias cfg_textColor: colorField.text
    property alias cfg_showWeather: weatherCheck.checked
    property alias cfg_cityName: cityField.text
    property alias cfg_pomodoroMinutes: pomoSpin.value
    property alias cfg_showMusicPulse: pulseCheck.checked
    Kirigami.FormLayout {
        QQC2.CheckBox { id: stencilCheck; Kirigami.FormData.label: "Tipografía:"; text: "Cortes geométricos estilo Modern Clock" }
        QQC2.CheckBox { id: autoScaleCheck; Kirigami.FormData.label: "Escalado:"; text: "Ajustar tamaño automáticamente al estirar el widget" }
        QQC2.SpinBox { id: sizeSpin; enabled: !autoScaleCheck.checked; Kirigami.FormData.label: "Tamaño manual (px):"; from: 32; to: 140; stepSize: 4 }
        QQC2.CheckBox { id: hour24Check; Kirigami.FormData.label: "Formato de hora:"; text: "Usar formato 24 horas" }
        QQC2.CheckBox { id: secCheck; Kirigami.FormData.label: "Segundos:"; text: "Mostrar segundos" }
        QQC2.CheckBox { id: weatherCheck; Kirigami.FormData.label: "Clima:"; text: "Mostrar temperatura junto a la fecha" }
        QQC2.TextField { id: cityField; enabled: weatherCheck.checked; Kirigami.FormData.label: "Ciudad (Open-Meteo):"; placeholderText: "Ej: Valledupar, Bogotá, Madrid" }
        QQC2.SpinBox { id: pomoSpin; Kirigami.FormData.label: "Duración Pomodoro (min):"; from: 5; to: 90; stepSize: 5 }
        QQC2.CheckBox { id: pulseCheck; Kirigami.FormData.label: "Música MPRIS:"; text: "Mostrar pulso sutil al reproducir música" }
        RowLayout {
            Kirigami.FormData.label: "Color del texto:"
            QQC2.TextField { id: colorField; implicitWidth: 100; placeholderText: "#FFFFFF" }
            Repeater {
                model: ["#FFFFFF", "#38BDF8", "#A855F7", "#34D399", "#F43F5E"]
                delegate: QQC2.ToolButton {
                    implicitWidth: 26; implicitHeight: 26
                    background: Rectangle { radius: 13; color: modelData; border.width: 1; border.color: "#64748B" }
                    onClicked: colorField.text = modelData
                }
            }
        }
    }
}
