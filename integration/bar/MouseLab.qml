import QtQuick
import Quickshell
import qs.Ui
import qs.Commons
import qs.Commons as Commons

BarWidget {
  id: root
  moduleName: "local.mouse-lab"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰍽"
    fixedWidth: 26
    tooltipText: strings.t("tip")
    onPressed: function(button) {
      if (button === Qt.LeftButton) Quickshell.execDetached(["omarchy-mouse-lab"])
      if (button === Qt.RightButton) Quickshell.execDetached(["omarchy-mouse-lab", "bar", "hide"])
    }
  }
}
