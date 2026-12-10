pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Controls.impl as ControlVisuals
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.modules.components
import qs.modules.services
import qs.modules.theme
import "../../mods/mnojz.proton-vpn" as Vpn

Item {
    id: root

    required property var bar
    property bool vertical: false
    property bool layerEnabled: true
    property real startRadius: 0
    property real endRadius: 0
    readonly property bool hyprland: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") !== ""

    readonly property string connectionStatus: Vpn.ProtonVpnService.connection.status || ""
    readonly property string description: connectionStatus ? "Proton VPN · " + connectionStatus : "Proton VPN"

    Layout.preferredWidth: 36
    Layout.preferredHeight: 36
    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical

    Button {
        id: button
        anchors.fill: parent
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: root.description
        onClicked: popup.visible ? popup.close() : popup.open()
        background: StyledRect {
            id: buttonBackground
            variant: popup.visible || button.hovered ? "focus" : "bg"
            enableShadow: root.layerEnabled
            topLeftRadius: root.startRadius
            bottomLeftRadius: root.startRadius
            topRightRadius: root.endRadius
            bottomRightRadius: root.endRadius
        }
        contentItem: Item {
            ControlVisuals.IconImage {
                anchors.centerIn: parent
                width: Math.round(Styling.fontSize(5) * 0.8)
                height: width
                source: "../../mods/mnojz.proton-vpn/proton-vpn-monochrome.svg"
                sourceSize: Qt.size(width, height)
                color: root.connectionStatus === "Connected" ? Colors.green : Colors.primary
                opacity: root.connectionStatus === "Connected" ? 1 : 0.75
            }
        }
        StyledToolTip {
            show: button.hovered && !popup.visible
            tooltipText: root.description
        }
    }

    HyprlandFocusGrab {
        active: root.hyprland && popup.visible
        windows: popup.visible ? [popup, root.bar.QsWindow.window] : []
        onCleared: popup.close()
    }

    // A layer-shell window can accept keyboard input on Wayland.
    PanelWindow {
        id: popup
        readonly property string groupId: "bar"
        readonly property int gap: 5
        readonly property int screenWidth: root.bar.screen?.width ?? 900
        readonly property int screenHeight: root.bar.screen?.height ?? 650

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        screen: root.bar.screen
        visible: false
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "ambxst-proton-vpn"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        mask: root.hyprland ? inputRegion : null

        Region {
            id: inputRegion
            item: panel
        }

        function reposition() {
            const window = button.Window.window;
            if (!window)
                return;
            const origin = button.mapToItem(null, 0, 0);
            const bx = window.x + origin.x;
            const by = window.y + origin.y;
            const position = root.bar.barPosition;
            let x = bx + (button.width - panel.width) / 2;
            let y = position === "bottom" ? by - panel.height - gap : by + button.height + gap;
            if (root.vertical) {
                x = position === "right" ? bx - panel.width - gap : bx + button.width + gap;
                y = by + (button.height - panel.height) / 2;
            }
            panel.x = Math.max(gap, Math.min(x, screenWidth - panel.width - gap));
            panel.y = Math.max(gap, Math.min(y, screenHeight - panel.height - gap));
        }

        function open() {
            if (visible)
                return;
            Visibilities.registerBarPopup(popup);
            panel.reset();
            Vpn.ProtonVpnService.refresh();
            reposition();
            visible = true;
        }

        function close() {
            if (!visible)
                return;
            visible = false;
            Vpn.ProtonVpnService.cancelSignIn();
            panel.reset();
            Visibilities.unregisterBarPopup(popup);
        }

        Component.onDestruction: {
            if (visible)
                close();
        }

        Timer {
            running: popup.visible
            repeat: true
            interval: 120
            onTriggered: popup.reposition()
        }

        Shortcut {
            sequence: "Escape"
            enabled: popup.visible
            onActivated: {
                if (!panel.goBack())
                    popup.close();
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.hyprland
            acceptedButtons: Qt.AllButtons
            onPressed: popup.close()
        }

        Vpn.ProtonVpnPanel {
            id: panel
            width: Math.min(344, popup.screenWidth - 16)
            height: Math.min(preferredHeight, popup.screenHeight - 72)
            onCloseRequested: popup.close()
            onHeightChanged: if (popup.visible)
                popup.reposition()
            onWidthChanged: if (popup.visible)
                popup.reposition()
        }
    }
}
