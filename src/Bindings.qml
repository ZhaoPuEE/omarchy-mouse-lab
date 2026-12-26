import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: panel
    objectName: "assignmentEditor"
    required property var host
    property int buttonIndex: 0
    property bool macro: false
    property bool recording: false
    property bool dirty: false
    property string macroId: ""
    property var steps: []
    property double last: 0
    property string hint: ""
    property var macros: host.profile.macros
    property var ids: Object.keys(macros)
    property var action: host.profile.buttons[buttonIndex]
    property var symbols: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".split("").concat(["F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12", "Return", "Tab", "space", "Escape", "BackSpace", "Delete", "Insert", "Print", "Home", "End", "Page_Up", "Page_Down", "Left", "Right", "Up", "Down", "Super_L", "Control_L", "Shift_L", "Alt_L", "Caps_Lock", "XF86AudioMute", "XF86AudioPlay", "XF86AudioPrev", "XF86AudioNext", "XF86AudioRaiseVolume", "XF86AudioLowerVolume", "XF86MonBrightnessUp", "XF86MonBrightnessDown"])
    function render(key) {
        return key.split("+").map(k => host.keyTitle(k)).join(" + ");
    }
    function begin(i) {
        buttonIndex = i;
        macro = !!macros[action];
        loadMacro(macro ? action : "");
        for (let j = 0; j < 4; j++)
            mods.itemAt(j).chosen = false;
        keyBox.currentIndex = 21;
        open();
    }
    function loadMacro(id) {
        macroId = id;
        steps = id ? JSON.parse(JSON.stringify(macros[id].steps)) : [];
        titleField.text = id ? macros[id].name : "";
        recording = false;
        dirty = false;
        hint = "";
    }
    function cancelEdit() {
        recording = false;
        if (dirty)
            discard.open();
        else
            close();
    }
    function finish(p) {
        if (host.commit(p)) {
            dirty = false;
            recording = false;
            close();
        } else
            hint = backend.error;
    }
    function assign(key) {
        let p = host.copy();
        p.buttons[buttonIndex] = key;
        finish(p);
    }
    function insert(key, now) {
        if (!macro) {
            assign(key);
            return;
        }
        if (steps.length >= 100) {
            recording = false;
            hint = qsTr("100 step limit");
            return;
        }
        let a = steps.slice();
        if (a.length && last && now)
            a[a.length - 1] = [a[a.length - 1][0], Math.min(10000, Math.max(65, now - last))];
        last = now;
        steps = a.concat([[key, 120]]);
        dirty = true;
        Qt.callLater(() => sequence.positionViewAtEnd());
    }
    function saveMacro() {
        let p = host.copy(), id = macroId || ("m" + Date.now());
        p.macros[id] = {
            name: titleField.text.trim(),
            steps: steps
        };
        p.buttons[buttonIndex] = id;
        finish(p);
    }
    function removeMacro() {
        let p = host.copy();
        delete p.macros[macroId];
        p.buttons = p.buttons.map(k => k === macroId ? "native" : k);
        finish(p);
    }
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: 588
    height: Math.min(macro ? 572 : 526, host.height - 20)
    padding: 24
    modal: true
    focus: true
    closePolicy: Popup.NoAutoClose
    background: Rectangle {
        color: panel.host.lightMode ? panel.host.surface : "#181b28"
        border.color: panel.host.border
        radius: Math.max(6, theme.radius)
    }
    Overlay.modal: Rectangle {
        color: panel.host.lightMode ? "#54101c36" : "#b4080911"
    }
    onAboutToHide: recording = false
    onClosed: {
        dirty = false;
        hint = "";
    }
    onRecordingChanged: if (recording) {
        hint = "";
        last = 0;
        capture.forceActiveFocus();
    }
    Connections {
        target: host
        function onActiveChanged() {
            if (!host.active)
                panel.recording = false;
        }
    }
    component Btn: AbstractButton {
        id: b
        property bool chosen: false
        implicitHeight: 38
        implicitWidth: lbl.implicitWidth + 27
        opacity: enabled ? 1 : 0.38
        contentItem: Text {
            id: lbl
            text: b.text
            color: b.chosen ? panel.host.accent : panel.host.ink
            font.pixelSize: 14
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 4
            color: b.chosen ? panel.host.selection : b.hovered ? panel.host.hoverFill : panel.host.controlFill
            border.color: b.visualFocus || b.chosen ? panel.host.accent : "transparent"
        }
    }
    component Caption: Text {
        color: panel.host.sub
        font.pixelSize: 14
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }
    contentItem: Item {
        id: capture
        focus: true
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                if (panel.recording)
                    panel.recording = false;
                else
                    panel.cancelEdit();
                return;
            }
            if (!panel.recording)
                return;
            event.accepted = true;
            if (event.isAutoRepeat || [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta].includes(event.key))
                return;
            let combo = backend.keyName(event.key, event.modifiers);
            if (combo) {
                panel.hint = "";
                panel.insert(combo, Date.now());
            } else
                panel.hint = qsTr("This key is unavailable. Use the picker.");
        }
        ColumnLayout {
            anchors.fill: parent
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Caption {
                    text: (panel.host.info.generic ? "" : (["G5", "G4", "G3"][panel.buttonIndex] + "   ")) + panel.host.names[panel.buttonIndex]
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                    color: panel.host.ink
                }
                Item {
                    Layout.fillWidth: true
                }
                Btn {
                    text: qsTr("Cancel")
                    onClicked: panel.cancelEdit()
                }
            }
            RowLayout {
                spacing: 4
                Btn {
                    text: qsTr("Keys & shortcuts")
                    chosen: !panel.macro
                    enabled: !panel.dirty
                    Layout.fillWidth: true
                    onClicked: {
                        panel.recording = false;
                        panel.macro = false;
                    }
                }
                Btn {
                    text: qsTr("Macros")
                    chosen: panel.macro
                    Layout.fillWidth: true
                    onClicked: {
                        panel.recording = false;
                        panel.macro = true;
                    }
                }
            }
            RowLayout {
                visible: panel.macro
                Layout.fillWidth: true
                ComboBox {
                    id: library
                    Layout.preferredWidth: 195
                    enabled: !panel.dirty && !panel.recording
                    model: [qsTr("New macro")].concat(panel.ids.map(k => panel.macros[k].name))
                    currentIndex: panel.ids.indexOf(panel.macroId) + 1
                    onActivated: function (index) {
                        panel.loadMacro(index ? panel.ids[index - 1] : "");
                    }
                }
                TextField {
                    id: titleField
                    objectName: "macroName"
                    Layout.fillWidth: true
                    enabled: !panel.recording
                    placeholderText: qsTr("Macro name")
                    maximumLength: 48
                    onTextEdited: panel.dirty = true
                }
                Btn {
                    text: qsTr("Delete")
                    visible: !!panel.macroId
                    enabled: !panel.recording
                    onClicked: deletion.open()
                }
            }
            Btn {
                objectName: "record"
                Layout.fillWidth: true
                implicitHeight: 48
                text: panel.recording ? qsTr("Listening…   Click here or press Esc to stop") : panel.macro ? qsTr("Record sequence") : qsTr("Press a key or shortcut")
                chosen: panel.recording
                onClicked: panel.recording = !panel.recording
            }
            RowLayout {
                enabled: !panel.recording
                spacing: 6
                Repeater {
                    id: mods
                    model: ["SUPER", "CTRL", "ALT", "SHIFT"]
                    delegate: Btn {
                        required property string modelData
                        text: panel.host.keyTitle(modelData)
                        onClicked: chosen = !chosen
                    }
                }
                ComboBox {
                    id: keyBox
                    Layout.fillWidth: true
                    Layout.minimumWidth: 112
                    model: panel.symbols.map(k => panel.host.keyTitle(k))
                }
                Btn {
                    text: panel.macro ? qsTr("Add") : qsTr("Assign")
                    chosen: true
                    objectName: "assign"
                    onClicked: {
                        let list = [];
                        for (let j = 0; j < 4; j++)
                            if (mods.itemAt(j).chosen)
                                list.push(mods.itemAt(j).modelData);
                        list.push(panel.symbols[keyBox.currentIndex]);
                        panel.insert(list.join("+"), 0);
                    }
                }
            }
            Caption {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: panel.hint || (panel.macro ? qsTr("%1 / 100 steps  ·  Delay after each step in ms").arg(panel.steps.length) : qsTr("Use the picker for shortcuts intercepted by Omarchy."))
                color: panel.hint ? panel.host.alert : panel.host.sub
            }
            GridLayout {
                visible: !panel.macro
                columns: 3
                columnSpacing: 8
                rowSpacing: 7
                enabled: !panel.recording
                Repeater {
                    model: ["SUPER+C", "SUPER+V", "SUPER+CTRL+V", "CTRL+C", "CTRL+V", "ALT+V", "CTRL+SHIFT+V", "ALT+Tab", "F8", "XF86AudioMute", "XF86AudioPlay", "Print"]
                    delegate: Btn {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 146
                        implicitHeight: 34
                        text: panel.render(modelData)
                        chosen: panel.action === modelData
                        onClicked: panel.assign(modelData)
                    }
                }
            }
            ListView {
                id: sequence
                visible: panel.macro
                clip: true
                spacing: 4
                Layout.fillHeight: true
                Layout.fillWidth: true
                enabled: !panel.recording
                model: panel.steps
                ScrollBar.vertical: ScrollBar {}
                delegate: RowLayout {
                    required property var modelData
                    required property int index
                    width: sequence.width - 12
                    height: 38
                    spacing: 10
                    Caption {
                        text: index + 1
                        Layout.preferredWidth: 28
                    }
                    Caption {
                        text: panel.render(modelData[0])
                        color: panel.host.ink
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    TextField {
                        Layout.preferredWidth: 86
                        text: modelData[1]
                        selectByMouse: true
                        visible: index + 1 < panel.steps.length
                        validator: IntValidator {
                            bottom: 65
                            top: 10000
                        }
                        onEditingFinished: {
                            if (!acceptableInput) {
                                text = modelData[1];
                                return;
                            }
                            if (Number(text) !== modelData[1] && index >= 0) {
                                let a = panel.steps.slice();
                                a[index] = [modelData[0], Number(text)];
                                panel.steps = a;
                                panel.dirty = true;
                            }
                        }
                        onActiveFocusChanged: if (!activeFocus && !acceptableInput)
                            text = modelData[1]
                    }
                    Caption {
                        text: "ms"
                        visible: index + 1 < panel.steps.length
                    }
                    Btn {
                        text: "×"
                        Accessible.name: qsTr("Remove step")
                        onClicked: {
                            let a = panel.steps.slice();
                            a.splice(index, 1);
                            panel.steps = a;
                            panel.dirty = true;
                        }
                    }
                }
                Caption {
                    visible: !panel.steps.length
                    anchors.centerIn: parent
                    text: qsTr("Add keys above or start recording")
                }
            }
            Item {
                visible: !panel.macro
                Layout.fillHeight: true
            }
            RowLayout {
                enabled: !panel.recording
                Layout.fillWidth: true
                Btn {
                    visible: !panel.macro
                    text: qsTr("Restore default")
                    onClicked: panel.assign("native")
                }
                Btn {
                    visible: !panel.macro
                    text: qsTr("Disable")
                    onClicked: panel.assign("off")
                }
                Caption {
                    visible: panel.macro
                    text: qsTr("Play once per click")
                }
                Item {
                    Layout.fillWidth: true
                }
                Btn {
                    visible: panel.macro
                    objectName: "saveMacro"
                    text: qsTr("Save & assign")
                    chosen: true
                    enabled: !!titleField.text.trim() && panel.steps.length > 0
                    onClicked: panel.saveMacro()
                }
            }
        }
    }
    Dialog {
        id: discard
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        focus: true
        title: qsTr("Discard this macro draft?")
        standardButtons: Dialog.Discard | Dialog.Cancel
        onDiscarded: {
            panel.dirty = false;
            panel.close();
        }
    }
    Dialog {
        id: deletion
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        focus: true
        title: qsTr("Delete this macro and clear its assignments?")
        standardButtons: Dialog.Yes | Dialog.No
        onAccepted: panel.removeMacro()
    }
}
