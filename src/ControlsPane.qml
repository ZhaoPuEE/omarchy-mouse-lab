import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Item {
    id: pane
    required property var host
    property var p: host.profile
    property bool typing: visible && (baseline.activeFocus || target.activeFocus)
    readonly property var colors: host.lightMode ? ["#007566", "#225eb6", "#7242b4", "#975006", "#b6325b"] : ["#76d7c7", "#76b5ff", "#bf9af6", "#f5bc69", "#f37d97"]
    property int current: p.levels[p.slot]
    property color activeColor: colors[p.slot]
    function stage(i, value) {
        let next = host.copy();
        next.slot = i;
        next.linear = true;
        if (value !== undefined)
            next.levels[i] = value;
        return host.commit(next);
    }
    function remove() {
        let next = host.copy();
        next.levels.splice(next.slot, 1);
        next.slot = Math.min(next.slot, next.levels.length - 1);
        host.commit(next);
    }
    component Txt: Text {
        color: pane.host.ink
        font.pixelSize: 15
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
    }
    component Rule: Rectangle {
        color: pane.host.line
        Layout.fillWidth: true
        implicitHeight: 1
    }
    component Flat: AbstractButton {
        id: b
        opacity: enabled ? 1 : 0.35
        implicitWidth: word.implicitWidth + 26
        implicitHeight: 34
        background: Rectangle {
            radius: 4
            color: b.hovered ? pane.host.hoverFill : pane.host.surface
            border.color: b.visualFocus ? pane.host.accent : "transparent"
        }
        contentItem: Txt {
            id: word
            text: b.text
            color: pane.host.accent
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 14
        }
    }
    component NumberField: TextField {
        id: number
        required property int amount
        signal applied(int n)
        inputMethodHints: Qt.ImhDigitsOnly
        selectByMouse: true
        maximumLength: 5
        horizontalAlignment: Text.AlignHCenter
        color: pane.host.ink
        validator: IntValidator {
            bottom: 50
            top: 50000
        }
        onActiveFocusChanged: if (activeFocus)
            selectAll()
        else if (!acceptableInput)
            text = amount
        onAmountChanged: text = amount
        Component.onCompleted: text = amount
        onEditingFinished: {
            if (acceptableInput && Number(text) !== amount)
                applied(Number(text));
            text = amount;
        }
        Keys.onEscapePressed: {
            text = amount;
            focus = false;
        }
    }
    ColumnLayout {
        visible: pane.host.tab === 1
        enabled: backend.integrated
        width: Math.min(680, parent.width - 80)
        anchors.centerIn: parent
        spacing: pane.height < 440 ? 5 : 14
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Rectangle {
                width: 12
                height: 12
                radius: 6
                color: pane.p.linear ? pane.activeColor : pane.host.sub
            }
            Txt {
                text: qsTr("Desktop DPI stages")
                font.pixelSize: 19
                font.weight: Font.Medium
            }
            Item {
                Layout.fillWidth: true
            }
            Txt {
                text: qsTr("Linear speed")
                color: pane.host.sub
            }
            Switch {
                objectName: "linear"
                checked: pane.p.linear
                onClicked: pane.host.patch("linear", checked)
            }
        }
        Rule {}
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12
            Flat {
                text: "−"
                implicitWidth: 38
                enabled: pane.current > 50
                onClicked: pane.stage(pane.p.slot, Math.max(50, pane.current - 50))
            }
            NumberField {
                id: target
                objectName: "targetDpi"
                amount: pane.current
                font.pixelSize: 38
                font.weight: Font.Medium
                color: pane.activeColor
                Layout.preferredWidth: 154
                Layout.preferredHeight: 64
                background: Rectangle {
                    color: "transparent"
                    border.color: target.activeFocus ? pane.activeColor : "transparent"
                    radius: 4
                }
                onApplied: n => pane.stage(pane.p.slot, n)
                Accessible.name: qsTr("Effective DPI")
            }
            Flat {
                text: "+"
                implicitWidth: 38
                enabled: pane.current < 50000
                onClicked: pane.stage(pane.p.slot, Math.min(50000, pane.current + 50))
            }
        }
        Txt {
            Layout.alignment: Qt.AlignHCenter
            font.pixelSize: 14
            color: pane.host.sub
            text: pane.p.linear ? qsTr("Effective DPI  ·  %1× desktop gain").arg((pane.current / pane.p.base).toFixed(2)) : qsTr("Adaptive speed is on. Pick a stage to switch to linear.")
        }
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 82
            property real interval: width / pane.p.levels.length
            Rectangle {
                y: 22
                x: parent.interval / 2
                width: parent.width - parent.interval
                height: 2
                color: pane.host.border
            }
            Repeater {
                model: pane.p.levels
                delegate: AbstractButton {
                    id: dot
                    required property int index
                    required property int modelData
                    property bool selected: pane.p.slot === index
                    width: parent.interval
                    height: 80
                    x: width * index
                    Accessible.name: qsTr("Stage %1").arg(index + 1) + " · " + modelData
                    background: Item {
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 7
                            width: 32
                            height: 32
                            radius: 16
                            color: pane.host.color
                            border.width: 2
                            border.color: dot.selected || dot.hovered || dot.visualFocus ? pane.colors[dot.index] : "transparent"
                            Rectangle {
                                anchors.centerIn: parent
                                width: dot.selected ? 18 : 14
                                height: width
                                radius: width / 2
                                color: pane.colors[dot.index]
                            }
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 48
                            text: dot.modelData
                            color: dot.selected ? pane.colors[dot.index] : pane.host.sub
                            font.weight: Font.Medium
                        }
                    }
                    onClicked: pane.stage(index)
                }
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10
            Flat {
                text: qsTr("Remove stage")
                enabled: pane.p.levels.length > 1
                onClicked: pane.remove()
            }
            Flat {
                text: qsTr("Add stage")
                enabled: pane.p.levels.length < 5
                onClicked: pane.stage(pane.p.levels.length, pane.current)
            }
            Flat {
                text: qsTr("Match baseline")
                onClicked: pane.stage(pane.p.slot, pane.p.base)
            }
        }
        Rule {}
        RowLayout {
            spacing: 16
            ColumnLayout {
                Layout.fillWidth: true
                Txt {
                    text: qsTr("Sensor baseline · this mouse")
                    font.weight: Font.Medium
                }
                Txt {
                    font.pixelSize: 13
                    Layout.fillWidth: true
                    color: pane.host.sub
                    wrapMode: Text.Wrap
                    text: pane.host.info.dpi ? qsTr("Sensor reports %1 DPI").arg(pane.host.info.dpi) : qsTr("No live reading. Enter the DPI set on the mouse.")
                }
            }
            Flat {
                visible: !!pane.host.info.dpi
                text: qsTr("Use reading")
                onClicked: pane.host.patch("base", pane.host.info.dpi)
            }
            NumberField {
                id: baseline
                objectName: "baselineDpi"
                amount: pane.p.base
                Layout.preferredWidth: 90
                Accessible.name: qsTr("Sensor baseline")
                onApplied: n => pane.host.patch("base", n)
            }
            Txt {
                text: "DPI"
                font.pixelSize: 13
                color: pane.host.sub
            }
        }
        Txt {
            text: qsTr("Only desktop motion changes. The mouse’s onboard settings stay untouched.")
            font.pixelSize: 13
            color: pane.host.sub
        }
    }
    RowLayout {
        width: Math.min(744, parent.width - 80)
        anchors.centerIn: parent
        spacing: 52
        visible: pane.host.tab === 2
        enabled: backend.integrated
        ColumnLayout {
            spacing: 14
            Layout.fillWidth: true
            RowLayout {
                Txt {
                    text: qsTr("Scroll speed")
                    font.pixelSize: 20
                    font.weight: Font.Medium
                }
                Item {
                    Layout.fillWidth: true
                }
                Txt {
                    text: Math.round(speed.value) + "%"
                    color: pane.host.accent
                    font.pixelSize: 22
                }
            }
            Slider {
                id: speed
                objectName: "wheelSpeed"
                Layout.fillWidth: true
                from: 10
                to: 300
                stepSize: 5
                snapMode: Slider.SnapAlways
                value: pane.p.scroll
                onPressedChanged: if (!pressed && Math.round(value) !== pane.p.scroll)
                    pane.host.patch("scroll", Math.round(value))
                onMoved: if (!pressed)
                    pane.host.patch("scroll", Math.round(value))
                Accessible.name: qsTr("Scroll speed")
            }
            RowLayout {
                Txt {
                    text: qsTr("Slower")
                    color: pane.host.sub
                    font.pixelSize: 13
                }
                Item {
                    Layout.fillWidth: true
                }
                Flat {
                    text: qsTr("Reset to 100%")
                    onClicked: pane.host.patch("scroll", 100)
                }
                Item {
                    Layout.fillWidth: true
                }
                Txt {
                    text: qsTr("Faster")
                    color: pane.host.sub
                    font.pixelSize: 13
                }
            }
            Rule {}
            RowLayout {
                Txt {
                    text: qsTr("Natural scrolling")
                    Layout.fillWidth: true
                }
                Switch {
                    checked: pane.p.natural
                    onClicked: pane.host.patch("natural", checked)
                }
            }
            RowLayout {
                Txt {
                    text: qsTr("Reverse in HopToDesk")
                    Layout.fillWidth: true
                }
                Switch {
                    checked: pane.p.hop
                    onClicked: pane.host.patch("hop", checked)
                }
            }
            Txt {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: pane.host.sub
                font.pixelSize: 13
                text: qsTr("The original direction returns when you leave the remote window.")
            }
        }
        Rectangle {
            color: pane.host.surface
            border.color: pane.host.line
            radius: Math.max(6, theme.radius)
            Layout.preferredWidth: 244
            Layout.preferredHeight: Math.min(pane.height - 24, 336)
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14
                Txt {
                    text: qsTr("Scroll here to test")
                    color: pane.host.accent
                    font.pixelSize: 15
                }
                ListView {
                    id: wheel
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: 100
                    currentIndex: 49
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AlwaysOn
                    }
                    delegate: Item {
                        required property int index
                        width: wheel.width - 24
                        height: 32
                        Txt {
                            height: parent.height
                            text: index + 1
                            font.pixelSize: 13
                            color: pane.host.sub
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 34
                            height: 4
                            radius: 2
                            width: parent.width * (.35 + (index * 17 % 43) / 100)
                            color: index % 5 ? (pane.host.lightMode ? "#c8cedd" : "#494f67") : pane.host.accent
                        }
                    }
                    Component.onCompleted: positionViewAtIndex(49, ListView.Center)
                }
            }
        }
    }
}
