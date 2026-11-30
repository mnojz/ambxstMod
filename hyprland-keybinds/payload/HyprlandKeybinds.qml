pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.modules.globals
import qs.modules.services
import qs.modules.theme

Item {
    id: root

    property bool opened: false
    property ShellScreen selectedScreen: null
    property var rows: []
    property string revision: ""
    property bool ready: false
    property bool busy: false
    property string message: ""
    property bool editing: false
    property bool capturing: false
    property var entry: null
    readonly property var actions: [
        { title: "Run command", id: "command", hint: "Command" },
        { title: "Close active window", id: "close", hint: "" },
        { title: "Toggle floating", id: "float", hint: "" },
        { title: "Switch workspace", id: "workspace", hint: "Workspace, e.g. 3" },
        { title: "Move active window to workspace", id: "move_workspace", hint: "Workspace, e.g. 3" },
        { title: "Toggle special workspace", id: "special", hint: "Name, e.g. scratchpad" }
    ]
    readonly property var matches: {
        const query = search.text.trim().toLowerCase().split(/\s+/);
        return rows.filter(row => {
            const text = [row.combo, row.title, row.detail, row.submap].join(" ").toLowerCase();
            return query.every(part => text.includes(part));
        });
    }

    function toggle() {
        if (opened) {
            opened = false;
        } else if (!GlobalStates.lockscreenVisible) {
            selectedScreen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
                ?? Quickshell.screens[0];
            finishEdit();
            search.clear();
            opened = true;
            search.forceActiveFocus();
            request("list");
        }
    }

    function finishEdit() {
        capturing = false;
        editing = false;
        entry = null;
        message = "";
        search.forceActiveFocus();
    }

    function edit(row) {
        entry = row;
        combo.text = row?.combo ?? "";
        const record = row?.record;
        action.currentIndex = actions.findIndex(item => item.id === record?.kind);
        value.text = record?.value ?? "";
        description.text = row?.description ?? "";
        message = "";
        editing = true;
        description.forceActiveFocus();
        description.selectAll();
    }

    function keyChord(event) {
        const names = {
            [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "KP_Enter", [Qt.Key_Tab]: "Tab",
            [Qt.Key_Backtab]: "Tab", [Qt.Key_Space]: "space", [Qt.Key_Backspace]: "BackSpace",
            [Qt.Key_Delete]: "Delete", [Qt.Key_Insert]: "Insert", [Qt.Key_Home]: "Home",
            [Qt.Key_End]: "End", [Qt.Key_PageUp]: "Prior", [Qt.Key_PageDown]: "Next",
            [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down",
            [Qt.Key_Comma]: "comma", [Qt.Key_Period]: "period", [Qt.Key_Slash]: "slash",
            [Qt.Key_Minus]: "minus", [Qt.Key_Equal]: "equal", [Qt.Key_Semicolon]: "semicolon",
            [Qt.Key_Apostrophe]: "apostrophe", [Qt.Key_QuoteLeft]: "grave", [Qt.Key_Backslash]: "backslash",
            [Qt.Key_BracketLeft]: "bracketleft", [Qt.Key_BracketRight]: "bracketright"
        };
        let key = names[event.key];
        if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F35)
            key = "F" + (event.key - Qt.Key_F1 + 1);
        if ((event.key >= Qt.Key_A && event.key <= Qt.Key_Z)
                || (event.key >= Qt.Key_0 && event.key <= Qt.Key_9))
            key = String.fromCharCode(event.key);
        if (!key)
            return "";
        const modifiers = [
            [Qt.MetaModifier, "SUPER"], [Qt.ControlModifier, "CTRL"],
            [Qt.AltModifier, "ALT"], [Qt.ShiftModifier, "SHIFT"]
        ];
        return modifiers.filter(pair => event.modifiers & pair[0]).map(pair => pair[1]).concat(key).join(" + ");
    }

    function request(operation, data) {
        if (busy)
            return;
        message = "";
        busy = true;
        const script = Qt.resolvedUrl("keybinds.py").toString().replace(/^file:\/\//, "");
        backend.command = ["python3", decodeURIComponent(script), operation];
        if (data)
            backend.command = backend.command.concat([JSON.stringify(data)]);
        backend.running = true;
    }

    function save() {
        request("save", {
            revision: revision,
            identity: entry?.identity ?? "",
            original: entry?.chord ?? "",
            combo: combo.text,
            action: actions[action.currentIndex]?.id ?? "",
            value: value.text,
            description: description.text
        });
    }

    Connections {
        target: GlobalShortcuts
        function onHyprlandKeybindsRequested() { root.toggle(); }
    }

    Connections {
        target: GlobalStates
        function onLockscreenVisibleChanged() {
            if (GlobalStates.lockscreenVisible)
                root.opened = false;
        }
    }

    Process {
        id: backend
        stdout: StdioCollector {}
        onExited: (exitCode, exitStatus) => {
            root.busy = false;
            try {
                if (exitCode !== 0)
                    throw Error("Could not start the keybind helper.");
                const result = JSON.parse(stdout.text);
                if (result.error)
                    throw Error(result.error);
                root.rows = result.rows;
                root.ready = result.ready;
                root.revision = result.revision;
                if (command[2] === "save")
                    root.finishEdit();
            } catch (error) {
                root.message = error.message;
            }
        }
    }

    component ActionButton: Controls.Button {
        id: button
        property bool accent: false
        implicitHeight: 34
        leftPadding: 12
        rightPadding: 12
        hoverEnabled: true
        background: Rectangle {
            radius: 9
            color: button.accent && button.enabled ? Colors.primary
                : button.hovered || button.activeFocus ? Colors.surfaceContainerHighest
                : Colors.surfaceContainerHigh
        }
        contentItem: Text {
            text: button.text
            color: button.accent && button.enabled ? Colors.overPrimary : Colors.overSurface
            opacity: button.enabled ? 1 : 0.45
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    component Field: Controls.TextField {
        id: field
        property bool focusOutline: true
        implicitHeight: 36
        leftPadding: 11
        rightPadding: 11
        color: Colors.overSurface
        placeholderTextColor: Colors.overSurfaceVariant
        selectionColor: Colors.primary
        selectedTextColor: Colors.overPrimary
        font.pixelSize: 14
        background: Rectangle {
            radius: 9
            color: Colors.surfaceContainerHigh
            border.width: field.focusOutline && field.activeFocus ? 1 : 0
            border.color: Colors.primary
        }
    }

    component EditorLabel: Text {
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        color: Colors.overSurface
        font.pixelSize: 13
    }

    component Keycap: Item {
        id: cap
        required property string keyName
        readonly property string key: keyName.toUpperCase()
        readonly property var legends: ({
            SUPER: "Super", SUPER_L: "Super L", SUPER_R: "Super R",
            CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift", CAPS: "Caps",
            ESCAPE: "Esc", SPACE: "␣", TAB: "⇥", PERIOD: ".", COMMA: ",",
            SLASH: "/", BACKSLASH: "\\", SEMICOLON: ";", APOSTROPHE: "'",
            MINUS: "−", EQUAL: "=", GRAVE: "`", DELETE: "Del",
            PAGE_UP: "PgUp", PAGE_DOWN: "PgDn", PRIOR: "PgUp", NEXT: "PgDn"
        })
        readonly property var symbols: ({
            RETURN: Icons.enter, KP_ENTER: Icons.enter, BACKSPACE: Icons.backspace,
            UP: Icons.arrowUp, DOWN: Icons.arrowDown, LEFT: Icons.arrowLeft, RIGHT: Icons.arrowRight,
            XF86AUDIORAISEVOLUME: Icons.speakerHigh, XF86AUDIOLOWERVOLUME: Icons.speakerLow,
            XF86AUDIOMUTE: Icons.speakerSlash, XF86AUDIOMICMUTE: Icons.micSlash,
            XF86AUDIOPAUSE: Icons.pause, XF86AUDIOPLAY: Icons.play,
            XF86AUDIOPREV: Icons.previous, XF86AUDIONEXT: Icons.next,
            XF86MONBRIGHTNESSUP: Icons.sun, XF86MONBRIGHTNESSDOWN: Icons.sunDim,
            XF86WEBCAM: Icons.camera, XF86TOOLS: Icons.gear
        })
        readonly property bool mouseKey: /^MOUSE[:_]/.test(key)
        readonly property string symbol: symbols[key] ?? ""
        readonly property string legend: legends[key] ?? (/^CODE:/.test(key) ? "#" + key.slice(5) : keyName)
        implicitHeight: 32
        implicitWidth: Math.max(key === "SPACE" ? 58 : 33, face.implicitWidth + 16)
        Accessible.name: keyName
        Controls.ToolTip.visible: capHover.hovered && (mouseKey || symbol.length > 0)
        Controls.ToolTip.text: ({
            "MOUSE:272": "Left mouse button", "MOUSE:273": "Right mouse button",
            "MOUSE:274": "Middle mouse button", MOUSE_UP: "Scroll up", MOUSE_DOWN: "Scroll down"
        })[key] ?? keyName
        Controls.ToolTip.delay: 450

        HoverHandler { id: capHover }

        Rectangle {
            anchors.fill: parent
            radius: 7
            color: Colors.surfaceContainerLowest
            border.width: 1
            border.color: Colors.outlineVariant
        }

        Rectangle {
            anchors.fill: parent
            anchors.bottomMargin: 3
            radius: 7
            color: Colors.surfaceContainerHigh
            border.width: 1
            border.color: Colors.outlineVariant
        }

        Text {
            id: face
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -2
            visible: !cap.mouseKey || !mouseDiagram.visible
            text: cap.mouseKey ? Icons.mouse : cap.symbol || cap.legend
            font.family: cap.mouseKey || cap.symbol ? Icons.font : ""
            font.pixelSize: cap.mouseKey || cap.symbol ? 17 : 13
            font.weight: Font.DemiBold
            color: Colors.overSurface
            textFormat: Text.PlainText
        }

        Canvas {
            id: mouseDiagram
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -2
            width: 22
            height: 22
            visible: ["MOUSE:272", "MOUSE:273", "MOUSE:274", "MOUSE_UP", "MOUSE_DOWN"].includes(cap.key)
            property color ink: Colors.overSurface
            property color accent: Colors.primary
            onInkChanged: requestPaint()
            onAccentChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.clearRect(0, 0, width, height);
                ctx.beginPath();
                ctx.moveTo(11, 1.5);
                ctx.bezierCurveTo(15, 1.5, 17.5, 4, 17.5, 8);
                ctx.lineTo(17.5, 14);
                ctx.bezierCurveTo(17.5, 18, 15, 20.5, 11, 20.5);
                ctx.bezierCurveTo(7, 20.5, 4.5, 18, 4.5, 14);
                ctx.lineTo(4.5, 8);
                ctx.bezierCurveTo(4.5, 4, 7, 1.5, 11, 1.5);
                ctx.closePath();
                ctx.save();
                ctx.clip();
                ctx.fillStyle = accent;
                if (cap.key === "MOUSE:272")
                    ctx.fillRect(4, 1, 7, 8);
                else if (cap.key === "MOUSE:273")
                    ctx.fillRect(11, 1, 7, 8);
                ctx.restore();
                ctx.strokeStyle = ink;
                ctx.lineWidth = 1.5;
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(4.5, 9);
                ctx.lineTo(17.5, 9);
                ctx.moveTo(11, 2);
                ctx.lineTo(11, 9);
                ctx.stroke();
                if (cap.key === "MOUSE:274") {
                    ctx.fillStyle = accent;
                    ctx.fillRect(9.5, 3, 3, 5);
                } else if (cap.key === "MOUSE_UP" || cap.key === "MOUSE_DOWN") {
                    const direction = cap.key === "MOUSE_UP" ? -1 : 1;
                    ctx.strokeStyle = accent;
                    ctx.beginPath();
                    ctx.moveTo(8, 15 - direction * 2);
                    ctx.lineTo(11, 15 + direction);
                    ctx.lineTo(14, 15 - direction * 2);
                    ctx.stroke();
                }
            }
        }
    }

    PanelWindow {
        id: panel
        screen: root.selectedScreen
        visible: root.opened
        color: "transparent"
        implicitWidth: Math.max(1, Math.min(root.editing ? 520 : 840, (screen?.width ?? 980) - 32))
        implicitHeight: Math.max(1, Math.min(root.editing ? 300 : 595, (screen?.height ?? 660) - 32))
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "ambxst:keybinds"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            radius: 19
            color: Colors.background
            Keys.onEscapePressed: {
                if (root.editing && !root.busy)
                    root.finishEdit();
                else
                    root.opened = false;
            }

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    visible: !root.editing
                    spacing: 16
                    Text {
                        Layout.fillWidth: true
                        text: "Hyprland keybinds"
                        color: Colors.overBackground
                        elide: Text.ElideRight
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }
                    Field {
                        id: search
                        Layout.preferredWidth: Math.min(310, panel.width * 0.44)
                        focusOutline: false
                        placeholderText: "Search shortcuts"
                        Accessible.name: placeholderText
                        Keys.onBacktabPressed: event => {
                            if (addShortcutButton.enabled) {
                                addShortcutButton.forceActiveFocus();
                                event.accepted = true;
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.editing
                    text: root.busy ? "Loading…" : root.matches.length === root.rows.length
                        ? root.rows.length + " shortcuts" : root.matches.length + " of " + root.rows.length + " shortcuts"
                    color: Colors.overSurfaceVariant
                    font.pixelSize: 12
                }

                GridView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !root.editing
                    clip: true
                    bottomMargin: 58
                    model: visible ? root.matches : []
                    readonly property int columns: width >= 710 ? 2 : 1
                    cellWidth: (width - 12) / columns
                    cellHeight: 43
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: Controls.ScrollBar {}

                    delegate: Controls.ItemDelegate {
                        id: bindingRow
                        required property var modelData
                        width: list.cellWidth - 12
                        height: list.cellHeight
                        padding: 0
                        hoverEnabled: true
                        enabled: !!modelData.identity && !root.busy
                        Accessible.name: modelData.combo + " · " + modelData.title
                        onClicked: root.edit(modelData)
                        background: null
                        HoverHandler { cursorShape: bindingRow.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }

                        contentItem: RowLayout {
                            spacing: 8

                            Row {
                                id: keycaps
                                Layout.preferredWidth: Math.max(138, keycaps.implicitWidth)
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 4
                                Repeater {
                                    model: bindingRow.modelData.combo.split(" + ").filter(Boolean)
                                    delegate: Keycap {
                                        required property string modelData
                                        keyName: modelData
                                        width: implicitWidth
                                        height: implicitHeight
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: bindingRow.modelData.title
                                textFormat: Text.PlainText
                                color: bindingRow.enabled && (bindingRow.hovered || bindingRow.activeFocus) ? Colors.primary : Colors.overSurface
                                elide: Text.ElideRight
                                font.pixelSize: 13
                                Controls.ToolTip.visible: textHover.hovered && (truncated || bindingRow.modelData.submap.length > 0)
                                Controls.ToolTip.text: text + (bindingRow.modelData.submap ? " · " + bindingRow.modelData.submap : "")
                                Controls.ToolTip.delay: 400
                                HoverHandler { id: textHover }
                            }

                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.editing
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true
                        ActionButton {
                            text: "Cancel"
                            enabled: !root.busy
                            onClicked: root.finishEdit()
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.entry ? "Edit Shortcut" : "Add Custom Shortcut"
                            color: Colors.overBackground
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                        }
                        ActionButton {
                            text: root.busy ? "Saving…" : root.entry ? "Save" : "Add"
                            accent: true
                            enabled: !root.busy && !root.capturing && combo.text.trim().length > 0
                                && (root.entry?.kind === "existing" || (action.currentIndex >= 0
                                    && (!root.actions[action.currentIndex]?.hint || value.text.trim().length > 0)))
                            onClicked: root.save()
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 14
                        rowSpacing: 9

                        EditorLabel { text: "Name" }
                        Field {
                            id: description
                            Layout.fillWidth: true
                            maximumLength: 160
                            placeholderText: "Description (optional)"
                            Accessible.name: "Name"
                        }

                        EditorLabel { text: "Action" }
                        Field {
                            Layout.fillWidth: true
                            visible: root.entry?.kind === "existing"
                            readOnly: true
                            text: visible ? root.entry.detail : ""
                            Accessible.name: "Current action"
                        }
                        Controls.ComboBox {
                            id: action
                            Layout.fillWidth: true
                            visible: root.entry?.kind !== "existing"
                            model: root.actions
                            textRole: "title"
                            displayText: currentIndex < 0 ? "Choose an action" : currentText
                            palette.window: Colors.surfaceContainerHigh
                            palette.base: Colors.surfaceContainerHigh
                            palette.button: Colors.surfaceContainerHigh
                            palette.buttonText: Colors.overSurface
                            palette.text: Colors.overSurface
                            palette.highlight: Colors.primaryContainer
                            palette.highlightedText: Colors.overPrimaryContainer
                            Accessible.name: "Action"
                        }

                        EditorLabel {
                            visible: value.visible
                            text: action.currentIndex === 0 ? "Command" : "Target"
                        }
                        Field {
                            id: value
                            Layout.fillWidth: true
                            visible: action.visible && placeholderText.length > 0
                            placeholderText: root.actions[action.currentIndex]?.hint ?? ""
                            Accessible.name: placeholderText
                        }

                        EditorLabel { text: "Shortcut" }
                        RowLayout {
                            Layout.fillWidth: true

                            ActionButton {
                                id: capture
                                text: root.capturing ? "Press a shortcut…" : combo.text ? "Change…" : "Set Shortcut…"
                                Accessible.name: text
                                onClicked: {
                                    forceActiveFocus();
                                    root.capturing = !root.capturing;
                                }
                                onActiveFocusChanged: {
                                    if (!activeFocus)
                                        root.capturing = false;
                                }
                                Keys.onPressed: event => {
                                    if (!root.capturing)
                                        return;
                                    event.accepted = true;
                                    if (event.key === Qt.Key_Escape) {
                                        root.capturing = false;
                                        return;
                                    }
                                    const chord = root.keyChord(event);
                                    if (chord) {
                                        combo.text = chord;
                                        root.capturing = false;
                                    }
                                }
                            }
                            Field {
                                id: combo
                                Layout.fillWidth: true
                                placeholderText: "Enter keys manually"
                                Accessible.name: "Key combination"
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.message.length > 0 || (!root.busy && !root.ready)
                        || (!root.editing && !root.busy && root.matches.length === 0)
                    text: root.message || (!root.ready ? "Load the Ambxst Lua integration to enable editing." : "No matching keybinds.")
                    color: root.message ? Colors.error : Colors.overSurfaceVariant
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.pixelSize: 12
                }
            }

            Rectangle {
                visible: list.visible && list.columns === 2 && list.count > 1
                x: Math.round(content.x + list.x + list.cellWidth - 7)
                y: content.y + list.y
                width: 1
                height: list.height
                color: Colors.outlineVariant
            }

            ActionButton {
                id: addShortcutButton
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 20
                width: 42
                height: 42
                visible: !root.editing
                enabled: root.ready && !root.busy
                accent: true
                text: "+"
                Accessible.name: "Add shortcut"
                onClicked: root.edit(null)
                contentItem: Text {
                    text: Icons.plus
                    font.family: Icons.font
                    font.pixelSize: 19
                    color: parent.enabled ? Colors.overPrimary : Colors.overSurfaceVariant
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
