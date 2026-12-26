import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: app
    visible: true
    width: 1040
    height: 720
    minimumWidth: 780
    minimumHeight: 600
    title: "Omarchy Mouse Lab"
    readonly property bool lightMode: theme.light
    color: lightMode ? "#f6f7fb" : "#10121c"
    Material.theme: lightMode ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.roundedScale: theme.radius
    readonly property color ink: lightMode ? "#191f35" : "#f0f1f7"
    readonly property color sub: lightMode ? "#555f76" : "#a0a6ba"
    readonly property color line: lightMode ? "#d6dbe7" : "#2b2e40"
    readonly property color accent: theme.accent
    readonly property color surface: lightMode ? "#ffffff" : "#1b1e2c"
    readonly property color headerColor: lightMode ? "#ffffff" : "#141621"
    readonly property color border: lightMode ? "#c2c9da" : "#404357"
    readonly property color keySurface: lightMode ? "#ffffff" : "#212432"
    readonly property color hoverFill: lightMode ? "#e2e7f2" : "#30354c"
    readonly property color controlFill: lightMode ? "#edf0f7" : "#242838"
    readonly property color alert: lightMode ? "#b02832" : "#ffad9c"
    readonly property color selection: Qt.tint(surface, Qt.alpha(accent, lightMode ? 0.075 : 0.11))
    property int tab: 0
    property var profile: backend.profile
    property var info: backend.info
    property var names: [qsTr("Forward"), qsTr("Back"), qsTr("Middle click")]
    property bool editing: editor.visible
    property bool hasMouse: backend.selected !== ""
    property bool idle: !editing && !devices.visible && !preferences.visible && !scope.visible && !help.visible && !confirm.visible
    property string action: ""
    property string notice: ""
    onTabChanged: contentItem.forceActiveFocus()
    function copy() {
        return JSON.parse(JSON.stringify(profile));
    }
    function commit(p, intent) {
        return backend.change(p, intent || "edit");
    }
    function patch(key, value) {
        let p = copy();
        p[key] = value;
        return commit(p);
    }
    function editKey(i) {
        if (hasMouse && backend.integrated)
            editor.begin(i);
    }
    function keyTitle(k) {
        const a = {
            "CTRL": "Ctrl",
            "SUPER": "Super",
            "SHIFT": "Shift",
            "ALT": "Alt",
            "Return": "Enter",
            "space": "Space",
            "XF86AudioMute": qsTr("Mute"),
            "XF86AudioPlay": qsTr("Play / pause"),
            "XF86AudioRaiseVolume": qsTr("Volume up"),
            "XF86AudioLowerVolume": qsTr("Volume down"),
            "XF86MonBrightnessUp": qsTr("Brightness up"),
            "XF86MonBrightnessDown": qsTr("Brightness down"),
            "XF86AudioNext": qsTr("Next track"),
            "XF86AudioPrev": qsTr("Previous track")
        };
        return a[k] || k;
    }
    function linkName(d) {
        if (!d.connected)
            return qsTr("Offline");
        if (d.link === "Receiver")
            return qsTr("USB receiver");
        if (d.link === "USB cable")
            return qsTr("USB cable");
        if (d.link === "Bluetooth")
            return qsTr("Bluetooth");
        if (d.link === "USB")
            return qsTr("USB · cable or receiver");
        return d.link || "";
    }
    function showMessage(s) {
        notice = s;
        feedback.restart();
    }
    function ask(a) {
        action = a;
        confirm.open();
    }
    Connections {
        target: backend
        function onSaved() {
            app.showMessage(backend.demo ? qsTr("Preview only") : qsTr("Saved locally"));
        }
    }
    Timer {
        id: feedback
        interval: 1800
        onTriggered: app.notice = ""
    }
    Shortcut {
        sequence: "Q"
        context: Qt.ApplicationShortcut
        enabled: app.idle && !pages.typing
        onActivated: app.close()
    }
    Shortcut {
        sequence: "?"
        context: Qt.ApplicationShortcut
        enabled: app.idle
        onActivated: help.open()
    }
    Shortcut {
        sequence: "Space"
        context: Qt.ApplicationShortcut
        enabled: app.idle && !pages.typing
        onActivated: devices.open()
    }
    Shortcut {
        sequences: [StandardKey.Undo]
        context: Qt.ApplicationShortcut
        enabled: app.idle && !pages.typing
        onActivated: backend.undo(false)
    }
    Shortcut {
        sequence: "Ctrl+Shift+Z"
        context: Qt.ApplicationShortcut
        enabled: app.idle && !pages.typing
        onActivated: backend.undo(true)
    }
    onClosing: function (close) {
        if (editor.dirty) {
            close.accepted = false;
            editor.cancelEdit();
        }
    }
    onActiveChanged: if (active)
        backend.scan()
    component Txt: Text {
        color: app.ink
        font.pixelSize: 15
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }
    component Chip: AbstractButton {
        id: c
        property bool active: false
        implicitHeight: 36
        implicitWidth: label.implicitWidth + 28
        contentItem: Txt {
            id: label
            text: c.text
            font.pixelSize: 14
            horizontalAlignment: Text.AlignHCenter
            color: c.active ? app.accent : app.ink
        }
        background: Rectangle {
            radius: theme.radius
            color: c.hovered || c.active ? app.selection : "transparent"
            border.color: c.visualFocus ? app.accent : "transparent"
        }
        opacity: enabled ? 1 : 0.4
    }
    component AppearanceChoice: AbstractButton {
        id: choice
        required property string value
        readonly property bool selected: theme.mode === value
        objectName: "appearance-" + value
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 34
        Accessible.role: Accessible.RadioButton
        Accessible.checked: selected
        Accessible.name: text
        contentItem: Txt {
            text: choice.text
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 14
            font.weight: choice.selected ? Font.DemiBold : Font.Normal
            color: choice.selected ? theme.accentForeground : app.ink
        }
        background: Rectangle {
            radius: Math.min(4, theme.radius)
            color: choice.selected ? app.accent : choice.hovered ? app.hoverFill : "transparent"
            border.color: choice.visualFocus ? app.ink : "transparent"
        }
        onClicked: preferences.saveFailed = !theme.setMode(value)
    }
    component Panel: Popup {
        padding: 14
        parent: Overlay.overlay
        modal: true
        focus: true
        background: Rectangle {
            color: app.surface
            border.color: app.border
            radius: theme.radius
        }
        Overlay.modal: Rectangle {
            color: app.lightMode ? "#30101c36" : "#68060a12"
        }
    }
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true
        Rectangle {
            id: header
            width: parent.width
            height: 66
            color: app.headerColor
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                spacing: 11
                Image {
                    source: "qrc:/icon.svg"
                    width: 30
                    height: 30
                }
                Txt {
                    text: app.width < 930 ? "Mouse Lab" : "Omarchy Mouse Lab"
                    height: 30
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
            }
            Chip {
                id: selector
                anchors.centerIn: parent
                text: (app.info.title || qsTr("Choose a mouse")) + "    ⌄"
                width: Math.min(app.width * 0.30, implicitWidth)
                contentItem: Txt {
                    text: selector.text
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                }
                background: Rectangle {
                    color: selector.hovered ? app.controlFill : "transparent"
                    radius: theme.radius
                    border.color: app.line
                }
                onClicked: devices.open()
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Rectangle {
                    width: 7
                    height: 7
                    radius: 4
                    color: app.info.connected ? (app.lightMode ? "#147858" : "#7bdab7") : app.sub
                    anchors.verticalCenter: parent.verticalCenter
                }
                Txt {
                    height: 36
                    text: app.linkName(app.info)
                    color: app.sub
                    font.pixelSize: 13
                    visible: app.hasMouse && (app.width > 930 || implicitWidth < 104)
                }
                Txt {
                    height: 36
                    visible: app.info.battery !== undefined
                    text: (app.info.battery || 0) + "%"
                    font.pixelSize: 14
                }
                Chip {
                    objectName: "openPreferences"
                    text: "⚙︎"
                    implicitWidth: 42
                    Accessible.name: qsTr("Settings")
                    contentItem: Txt {
                        text: "⚙︎"
                        font.pixelSize: 23
                        horizontalAlignment: Text.AlignHCenter
                    }
                    onClicked: preferences.open()
                }
            }
            Rectangle {
                width: parent.width
                height: 1
                color: app.line
                anchors.bottom: parent.bottom
            }
        }
        Row {
            id: tabs
            anchors.horizontalCenter: parent.horizontalCenter
            y: 80
            Repeater {
                model: [qsTr("Assignments"), qsTr("Sensitivity"), qsTr("Wheel")]
                delegate: AbstractButton {
                    id: tabButton
                    required property int index
                    required property string modelData
                    width: 142
                    height: 44
                    contentItem: Txt {
                        text: tabButton.modelData
                        font.weight: Font.Medium
                        font.pixelSize: 16
                        horizontalAlignment: Text.AlignHCenter
                        color: app.tab === tabButton.index ? app.accent : (parent.hovered ? app.ink : app.sub)
                    }
                    background: Rectangle {
                        anchors.bottom: parent.bottom
                        height: app.tab === tabButton.index ? 2 : 1
                        color: app.tab === tabButton.index ? app.accent : app.line
                    }
                    onClicked: app.tab = index
                }
            }
        }
        Item {
            id: stage
            anchors {
                left: parent.left
                right: parent.right
                top: tabs.bottom
                bottom: bottom.top
            }
            visible: app.hasMouse && app.tab === 0
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: app.color
                    }
                    GradientStop {
                        position: 0.5
                        color: Qt.tint(app.color, Qt.alpha(app.accent, 0.065))
                    }
                    GradientStop {
                        position: 1
                        color: app.color
                    }
                }
            }
            Image {
                id: mouse
                anchors.centerIn: parent
                height: Math.min(stage.height * 0.96, stage.width * .56)
                width: height * 0.55
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                source: "qrc:/art/" + (app.info.generic || !backend.selected ? "pro" : backend.selected) + ".png"
                sourceSize.height: 1180
                opacity: app.info.generic ? 0.8 : 1
            }
            Repeater {
                model: 3
                delegate: Item {
                    id: callout
                    required property int index
                    property bool mid: index === 2
                    property bool active: target.hovered || target.visualFocus || tip.hovered || (editor.visible && editor.buttonIndex === index)
                    property real tx: mid ? stage.width / 2 : stage.width / 2 - mouse.paintedWidth * .428
                    property real ty: mouse.y + mouse.height * (mid ? 0.21 : (index === 0 ? 0.393 : 0.53))
                    property string key: app.profile.buttons[index] || "native"
                    property var parts: key === "native" ? [qsTr("Default")] : (key === "off" ? [qsTr("Disabled")] : (app.profile.macros[key] ? [app.profile.macros[key].name] : key.split("+").map(k => app.keyTitle(k))))
                    property int offset: Math.min(334, stage.width * .362)
                    property real endX: mid ? stage.width / 2 + offset - 60 : stage.width / 2 - offset + 56
                    property real endY: ty + stage.height * (mid ? -.054 : (index === 0 ? -.105 : .09))
                    anchors.fill: parent
                    Canvas {
                        id: wire
                        anchors.fill: parent
                        property color tint: callout.active ? app.accent : (app.lightMode ? "#707c98" : "#8d93ae")
                        onTintChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: requestPaint()
                        Connections {
                            target: callout
                            function onTxChanged() {
                                wire.requestPaint();
                            }
                            function onTyChanged() {
                                wire.requestPaint();
                            }
                        }
                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.reset();
                            ctx.strokeStyle = tint;
                            ctx.lineWidth = 1.2;
                            let sign = callout.mid ? 1 : -1;
                            ctx.beginPath();
                            ctx.moveTo(callout.tx, callout.ty);
                            let end = callout.endX;
                            ctx.lineTo(callout.tx + sign * 30, callout.ty);
                            ctx.lineTo(end - sign * 32, callout.endY);
                            ctx.lineTo(end, callout.endY);
                            ctx.stroke();
                        }
                    }
                    AbstractButton {
                        id: tip
                        x: callout.tx - 18
                        y: callout.ty - 18
                        width: 36
                        height: 36
                        background: Rectangle {
                            width: callout.active ? 13 : 9
                            height: width
                            radius: width / 2
                            anchors.centerIn: parent
                            color: callout.active ? app.accent : "#f0f1f7"
                            border.width: 1
                            border.color: "#5a6375"
                        }
                        Accessible.name: app.names[index]
                        onClicked: app.editKey(index)
                    }
                    AbstractButton {
                        id: target
                        x: callout.mid ? callout.endX + 11 : callout.endX - 161
                        y: callout.endY - 16
                        width: 150
                        height: 76
                        Accessible.name: app.names[index] + " " + callout.parts.join(" + ")
                        contentItem: Column {
                            spacing: 9
                            Row {
                                spacing: 8
                                Txt {
                                    text: app.info.generic ? app.names[index] : ["G5", "G4", "G3"][index]
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 18
                                    color: callout.active ? app.accent : app.ink
                                }
                                Txt {
                                    text: app.names[index]
                                    visible: !app.info.generic
                                    height: 23
                                    font.pixelSize: 13
                                    color: app.sub
                                }
                            }
                            Row {
                                spacing: 5
                                Repeater {
                                    model: callout.parts
                                    delegate: Rectangle {
                                        required property string modelData
                                        width: Math.min(160 / callout.parts.length, cap.implicitWidth + 17)
                                        height: 29
                                        radius: Math.min(4, theme.radius)
                                        border.color: callout.active ? app.accent : app.border
                                        color: app.keySurface
                                        Txt {
                                            id: cap
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            text: modelData
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: 13
                                        }
                                    }
                                }
                            }
                        }
                        onClicked: app.editKey(index)
                    }
                }
            }
        }
        ControlsPane {
            id: pages
            host: app
            anchors.fill: stage
            visible: app.hasMouse && app.tab !== 0
        }
        Column {
            visible: !app.hasMouse
            anchors.centerIn: stage
            spacing: 20
            Txt {
                text: qsTr("Connect a mouse")
                font.pixelSize: 24
                anchors.horizontalCenter: parent.horizontalCenter
            }
            Txt {
                text: qsTr("USB, wireless receiver or Bluetooth")
                color: app.sub
            }
            Chip {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Scan again")
                active: true
                onClicked: backend.scan()
            }
        }
        Item {
            id: bottom
            anchors.bottom: parent.bottom
            width: parent.width
            height: 80
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 15
                visible: app.hasMouse
                Chip {
                    active: true
                    text: (app.info.linked ? qsTr("Shared profile") : app.info.known ? qsTr("This mouse") : qsTr("Choose profile")) + "   ⌃"
                    onClicked: scope.open()
                }
                Chip {
                    text: app.profile.linear ? app.profile.levels[app.profile.slot] + " " + qsTr("effective DPI") : qsTr("Adaptive speed")
                    onClicked: app.tab = 1
                }
                Chip {
                    text: qsTr("Undo")
                    enabled: backend.canUndo
                    onClicked: backend.undo(false)
                }
            }
            Txt {
                width: parent.width - 24
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                text: backend.error || (!backend.integrated ? qsTr("Integration missing. Run omarchy-mouse-lab-setup install.") : app.notice || (backend.demo ? qsTr("Preview only") : !app.info.connected && app.hasMouse ? qsTr("Offline editing") : app.info.generic ? qsTr("Generic layout · button availability depends on the mouse") : ""))
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 13
                color: backend.error || !backend.integrated ? app.alert : app.sub
                elide: Text.ElideRight
            }
        }
    }
    Panel {
        id: devices
        y: 56
        x: (app.width - width) / 2
        width: 344
        height: Math.min(420, list.contentHeight + 28)
        ListView {
            id: list
            anchors.fill: parent
            clip: true
            model: backend.devices
            delegate: ItemDelegate {
                id: dev
                required property var modelData
                width: list.width
                height: 68
                contentItem: RowLayout {
                    spacing: 14
                    Image {
                        source: "qrc:/art/" + (dev.modelData.generic ? "pro" : dev.modelData.id) + ".png"
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 50
                        fillMode: Image.PreserveAspectFit
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Txt {
                            text: dev.modelData.title
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Txt {
                            text: app.linkName(dev.modelData)
                            color: app.sub
                            font.pixelSize: 12
                        }
                    }
                    Txt {
                        text: dev.modelData.id === backend.selected ? "✓" : ""
                        color: app.accent
                    }
                }
                onClicked: {
                    devices.close();
                    backend.select(modelData.id);
                }
            }
        }
    }
    Panel {
        id: scope
        width: 346
        height: 234
        x: (app.width - width) / 2
        y: app.height - height - 84
        Column {
            width: parent.width
            spacing: 5
            Txt {
                text: qsTr("Shared profile · %1 linked").arg(app.info.count || 0)
                color: app.sub
                height: 32
            }
            Chip {
                width: parent.width
                text: qsTr("Use shared settings")
                enabled: !app.info.linked
                onClicked: {
                    scope.close();
                    app.ask("join");
                }
            }
            Chip {
                width: parent.width
                text: qsTr("Share these settings")
                enabled: !app.info.linked
                onClicked: {
                    scope.close();
                    app.ask("publish");
                }
            }
            Chip {
                width: parent.width
                text: qsTr("Keep a separate copy")
                enabled: app.info.linked || !app.info.known
                onClicked: {
                    scope.close();
                    app.commit(app.copy(), "own");
                }
            }
            Chip {
                width: parent.width
                text: qsTr("Stop managing this mouse")
                enabled: app.info.known
                onClicked: {
                    scope.close();
                    app.ask("forget");
                }
            }
        }
    }
    Panel {
        id: preferences
        objectName: "preferences"
        property bool saveFailed: false
        onOpened: saveFailed = false
        width: 336
        height: preferenceList.implicitHeight + topPadding + bottomPadding
        x: app.width - width - 20
        y: 58
        Column {
            id: preferenceList
            width: parent.width
            spacing: 8
            RowLayout {
                width: parent.width
                Txt {
                    text: qsTr("Appearance")
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }
                Txt {
                    text: theme.mode === "system" ? (app.lightMode ? qsTr("System · Light") : qsTr("System · Dark")) : qsTr("This app only")
                    color: app.sub
                    font.pixelSize: 13
                }
            }
            Rectangle {
                width: parent.width
                height: 42
                radius: theme.radius
                color: app.controlFill
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4
                    AppearanceChoice {
                        value: "system"
                        text: qsTr("System")
                    }
                    AppearanceChoice {
                        value: "light"
                        text: qsTr("Light")
                    }
                    AppearanceChoice {
                        value: "dark"
                        text: qsTr("Dark")
                    }
                }
            }
            Txt {
                visible: preferences.saveFailed
                width: parent.width
                wrapMode: Text.Wrap
                color: app.alert
                text: qsTr("Could not save appearance. Check file permissions.")
                font.pixelSize: 13
            }
            Rectangle {
                width: parent.width
                height: 1
                color: app.line
            }
            Chip {
                text: qsTr("Refresh devices")
                width: parent.width
                onClicked: {
                    backend.scan();
                    preferences.close();
                }
            }
            Chip {
                text: backend.bar ? qsTr("Hide bar icon") : qsTr("Show bar icon")
                enabled: !backend.demo
                width: parent.width
                onClicked: {
                    backend.setBar(!backend.bar);
                    preferences.close();
                }
            }
            Chip {
                text: qsTr("Reset profile")
                width: parent.width
                enabled: app.hasMouse
                onClicked: {
                    preferences.close();
                    app.ask("reset");
                }
            }
            Chip {
                text: qsTr("Keyboard shortcuts")
                width: parent.width
                onClicked: {
                    preferences.close();
                    help.open();
                }
            }
            Txt {
                text: "Omarchy Mouse Lab   ·   v" + Qt.application.version
                color: app.sub
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: 12
            }
        }
    }
    Panel {
        id: confirm
        width: 420
        height: 180
        anchors.centerIn: parent
        Column {
            width: parent.width
            spacing: 16
            Txt {
                width: parent.width
                wrapMode: Text.Wrap
                height: 95
                text: app.action === "publish" ? qsTr("Replace the shared profile for all linked mice? Each mouse keeps its own sensor baseline.") : app.action === "join" ? qsTr("Use the shared buttons, macros, speed and wheel settings? Future edits affect all linked mice.") : app.action === "forget" ? qsTr("Remove this profile and its private macros? You can undo this until you quit.") : qsTr("Reset button, speed and wheel settings? This includes all mice linked to this profile.")
            }
            Row {
                spacing: 10
                anchors.right: parent.right
                Chip {
                    text: qsTr("Cancel")
                    onClicked: confirm.close()
                }
                Chip {
                    text: qsTr("Continue")
                    active: true
                    onClicked: {
                        confirm.close();
                        if (app.action === "reset")
                            backend.reset();
                        else
                            app.commit(app.copy(), app.action);
                    }
                }
            }
        }
    }
    Panel {
        id: help
        width: 370
        height: 154
        anchors.centerIn: parent
        Txt {
            anchors.centerIn: parent
            text: qsTr("Space   Switch mouse\nCtrl+Z   Undo\nCtrl+Shift+Z   Redo\n?   Shortcuts\nQ   Quit")
            lineHeight: 1.3
        }
    }
    Bindings {
        id: editor
        host: app
    }
}
