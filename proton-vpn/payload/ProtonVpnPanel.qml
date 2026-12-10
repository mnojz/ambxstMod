pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.config
import qs.modules.theme

Rectangle {
    id: root

    signal closeRequested
    readonly property var vpn: ProtonVpnService
    readonly property int bodySize: Math.max(12, Styling.fontSize(-1))
    readonly property int captionSize: Math.max(11, bodySize - 1)
    readonly property int loginRowGap: bodySize + 5
    readonly property int inset: 14
    readonly property string connectionTitle: vpn.activeAction === "connect" ? "Connecting…" : (vpn.activeAction === "disconnect" ? "Disconnecting…" : (vpn.connected ? "Protected" : (vpn.connection.status === "Disconnected" ? "Unprotected" : (vpn.busy ? "Checking…" : "Status unavailable"))))
    readonly property int preferredHeight: {
        if (vpn.stage === "ready") {
            const fullHeight = (pages.depth === 1 ? 470 : 452) + (bodySize - 12) * 6;
            const compactHeight = pages.currentItem?.compactHeight ?? 0;
            return compactHeight > 0 ? Math.min(fullHeight, compactHeight) : fullHeight;
        }
        if (vpn.stage === "checking")
            return 118;
        return (vpn.stage === "login" ? 297 + (bodySize - 12) * 6 : 178) + (vpn.error ? 50 : 0);
    }
    readonly property color surface: Colors.surface
    readonly property color edge: Colors.outlineVariant
    readonly property color ink: Colors.overBackground
    readonly property color muted: Colors.overSurfaceVariant
    readonly property color accent: Colors.primary
    readonly property color mint: Colors.green
    readonly property color danger: Colors.error
    readonly property url logo: Qt.resolvedUrl("proton-vpn.svg")
    property string countryCode: ""
    property string countryName: ""
    property var filters: []
    property bool random: false

    radius: Styling.radius(3)
    color: Colors.background
    border.color: edge
    clip: true

    function reset() {
        if (pages.depth > 1)
            pages.pop(pages.get(0), Controls.StackView.Immediate);
        email.clear();
        password.clear();
        secondFactor.clear();
        totp.checked = false;
        filters = [];
        random = false;
    }

    Connections {
        target: root.vpn
        function onStageChanged() {
            if (root.vpn.stage !== "ready" && pages.depth > 1)
                pages.pop(pages.get(0), Controls.StackView.Immediate);
        }
    }

    function goBack() {
        if (pages.depth < 2)
            return false;
        pages.pop();
        return true;
    }

    function connectTo(country, city, server) {
        vpn.request({
            action: "connect",
            country: country,
            city: city,
            server: server,
            flags: server ? [] : filters.concat(random ? ["random"] : [])
        });
    }

    function showCities(name, code) {
        countryName = name;
        countryCode = code;
        vpn.cities = [];
        pages.push(citiesPage);
        vpn.request({
            action: "cities",
            country: code
        });
    }

    function toggleFilter(id) {
        filters = filters.includes(id) ? filters.filter(value => value !== id) : filters.concat(id);
    }

    function flag(code) {
        return String.fromCodePoint(127397 + code.charCodeAt(0), 127397 + code.charCodeAt(1));
    }

    component BrandMark: Image {
        source: root.logo
        sourceSize: Qt.size(88, 88)
    }

    component Divider: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: root.edge
    }

    component Copy: Text {
        color: root.ink
        font.family: Styling.defaultFont
        font.pixelSize: root.bodySize
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }

    component Action: Controls.Button {
        id: control
        property bool primary: false
        property bool quiet: false
        property color textColor: primary ? Colors.overPrimary : root.ink
        property string glyph: ""
        implicitHeight: Math.max(32, contentItem.implicitHeight + 10)
        padding: 5
        hoverEnabled: true
        contentItem: Copy {
            text: control.glyph || control.text
            color: !control.enabled && !control.glyph ? root.muted : control.textColor
            opacity: !control.enabled && control.glyph ? 0.5 : 1
            font.family: control.glyph ? Icons.font : Styling.defaultFont
            font.pixelSize: control.glyph ? root.bodySize + 3 : root.bodySize
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 9
            color: {
                if (control.primary) {
                    if (!control.enabled)
                        return Qt.tint(root.surface, Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.20));
                    return control.hovered || control.down ? Qt.tint(root.accent, Qt.rgba(Colors.overPrimary.r, Colors.overPrimary.g, Colors.overPrimary.b, 0.10)) : root.accent;
                }
                if (control.down || control.checked || control.hovered)
                    return Colors.surfaceBright;
                return control.quiet ? "transparent" : root.surface;
            }
            border.color: control.visualFocus || control.checked ? root.accent : ((control.primary && control.enabled) || control.quiet ? "transparent" : root.edge)
        }
        Controls.ToolTip.visible: !!glyph && hovered
        Controls.ToolTip.text: text
    }

    component ConnectionAction: Action {
        primary: !vpn.connected
        textColor: vpn.connected ? root.danger : Colors.overPrimary
        enabled: !vpn.busy
        text: vpn.connected ? "Disconnect" : (vpn.connection.status ? "Connect" : "Retry")
        onClicked: {
            if (!vpn.connection.status)
                vpn.request({
                    action: "status"
                });
            else if (vpn.connected)
                vpn.request({
                    action: "disconnect"
                });
            else
                root.connectTo("", "", "");
        }
    }

    component Field: Controls.TextField {
        id: field
        implicitHeight: Math.max(34, contentHeight + 12)
        color: root.ink
        placeholderTextColor: root.muted
        selectionColor: root.accent
        selectedTextColor: Colors.overPrimary
        font.family: Styling.defaultFont
        font.pixelSize: root.bodySize
        leftPadding: 12
        rightPadding: 12
        selectByMouse: echoMode === TextInput.Normal
        background: Rectangle {
            radius: 9
            color: root.surface
            border.color: field.activeFocus ? root.accent : root.edge
        }
    }

    component Sheet: Controls.ScrollView {
        id: sheet
        clip: true
        contentWidth: availableWidth
        Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff
        Controls.ScrollBar.vertical.policy: Controls.ScrollBar.AlwaysOff
    }

    component Heading: RowLayout {
        property string title: ""
        Action {
            text: "Back"
            glyph: Icons.caretLeft
            quiet: true
            Layout.preferredWidth: 25
            onClicked: root.goBack()
        }
        Copy {
            Layout.fillWidth: true
            text: parent.title
            font.pixelSize: root.bodySize + 2
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }

    component LocationRow: Controls.ItemDelegate {
        id: row
        property string name: ""
        property string detail: ""
        property string mark: ""
        property string glyph: ""
        property bool locked: false
        text: name
        hoverEnabled: true
        implicitHeight: row.detail ? root.bodySize + root.captionSize + 15 : root.bodySize + 16
        Accessible.name: row.locked ? row.name + ", requires a paid plan" : row.name
        leftPadding: 7
        rightPadding: 7
        background: Rectangle {
            radius: 8
            color: row.hovered || row.visualFocus ? Colors.surfaceBright : "transparent"
            border.color: row.visualFocus ? root.accent : "transparent"
        }
        contentItem: RowLayout {
            spacing: 5
            Copy {
                visible: row.mark !== ""
                text: row.mark
                opacity: row.locked ? 0.65 : 1
                font.pixelSize: root.bodySize + 2
                Layout.preferredWidth: 17
            }
            ColumnLayout {
                spacing: 1
                Layout.fillWidth: true
                Copy {
                    Layout.fillWidth: true
                    text: row.name
                    color: row.locked ? root.muted : root.ink
                    elide: Text.ElideRight
                    font.weight: Font.Medium
                }
                Copy {
                    visible: row.detail !== ""
                    Layout.fillWidth: true
                    text: row.detail
                    color: root.muted
                    font.pixelSize: root.captionSize
                    elide: Text.ElideRight
                }
            }
            Copy {
                text: row.locked ? Icons.lock : row.glyph
                font.family: Icons.font
                color: row.locked ? root.muted : root.accent
            }
        }
    }

    function submitLogin() {
        if (vpn.busy || !email.text.trim() || !password.text)
            return;
        vpn.request({
            action: "signin",
            username: email.text.trim(),
            password: password.text,
            totp: totp.checked
        });
        password.clear();
    }

    ColumnLayout {
        id: mainLayout
        anchors.fill: parent
        anchors.margins: root.inset
        spacing: 7

        RowLayout {
            id: header
            Layout.fillWidth: true
            spacing: 5
            visible: vpn.stage === "ready"
            BrandMark {
                visible: pages.depth === 1
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
            }
            Action {
                visible: pages.depth > 1
                text: "Back"
                glyph: Icons.caretLeft
                quiet: true
                onClicked: root.goBack()
            }
            Copy {
                text: pages.currentItem?.pageTitle || "Proton VPN"
                font.pixelSize: root.bodySize + 3
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            Action {
                text: "Settings"
                glyph: Icons.gear
                quiet: true
                visible: pages.depth === 1
                enabled: !pages.busy
                Layout.preferredWidth: 27
                onClicked: pages.push(settingsPage)
            }
            Action {
                text: "Close"
                glyph: Icons.cancel
                quiet: true
                Layout.preferredWidth: 25
                onClicked: root.closeRequested()
            }
        }

        Rectangle {
            id: headerRule
            readonly property bool loading: vpn.busy && !vpn.polling && vpn.activeAction !== "signin"
            visible: vpn.stage === "ready" || loading
            Layout.fillWidth: true
            implicitHeight: 2
            color: root.edge
            clip: true
            Rectangle {
                id: progress
                visible: headerRule.loading
                width: parent.width * 0.30
                height: parent.height
                color: root.accent
                NumberAnimation on x {
                    from: -progress.width
                    to: progress.parent.width
                    duration: 1050
                    loops: Animation.Infinite
                    running: headerRule.loading
                }
            }
        }

        Controls.StackView {
            id: pages
            visible: vpn.stage === "ready"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            initialItem: dashboard
            pushEnter: Transition {
                NumberAnimation {
                    property: "x"
                    from: pages.width
                    to: 0
                    duration: Config.animDuration
                    easing.type: Easing.OutCubic
                }
            }
            pushExit: Transition {
                NumberAnimation {
                    property: "x"
                    from: 0
                    to: -pages.width * 0.28
                    duration: Config.animDuration
                    easing.type: Easing.OutCubic
                }
            }
            popEnter: Transition {
                NumberAnimation {
                    property: "x"
                    from: -pages.width * 0.28
                    to: 0
                    duration: Config.animDuration
                    easing.type: Easing.OutCubic
                }
            }
            popExit: Transition {
                NumberAnimation {
                    property: "x"
                    from: 0
                    to: pages.width
                    duration: Config.animDuration
                    easing.type: Easing.OutCubic
                }
            }
        }

        Item {
            visible: vpn.stage !== "ready"
            Layout.fillWidth: true
            Layout.fillHeight: true

            Sheet {
                anchors.fill: parent
                ColumnLayout {
                    width: parent.width
                    spacing: 5

                    Item {
                        Layout.fillWidth: true
                        Layout.topMargin: vpn.stage === "login" ? root.loginRowGap - root.inset : 4
                        Layout.bottomMargin: vpn.stage === "login" ? root.loginRowGap - 5 : 3
                        implicitHeight: brand.implicitHeight

                        Column {
                            id: brand
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4

                            BrandMark {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: vpn.stage === "login" ? 44 : 30
                                height: width
                            }
                            Copy {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Proton VPN"
                                font.pixelSize: root.bodySize + 6
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    Copy {
                        visible: vpn.stage === "checking"
                        Layout.alignment: Qt.AlignHCenter
                        color: root.muted
                        text: "Checking Proton VPN…"
                    }
                    Copy {
                        visible: vpn.stage === "missing"
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: root.muted
                        text: vpn.canInstall ? "Install the Proton VPN CLI for " + vpn.distro + "." : "Automatic installation is unavailable for " + vpn.distro + "."
                    }
                    Action {
                        visible: vpn.stage === "missing"
                        Layout.fillWidth: true
                        primary: true
                        enabled: !vpn.busy
                        text: vpn.activeAction === "install" ? "Installing…" : (vpn.canInstall ? "Install package" : "Open installation guide")
                        onClicked: vpn.canInstall ? vpn.request({
                            action: "install"
                        }) : Qt.openUrlExternally(vpn.installGuide)
                    }
                    Action {
                        visible: vpn.stage === "missing" || vpn.stage === "unavailable"
                        Layout.fillWidth: true
                        quiet: true
                        enabled: !vpn.busy
                        text: "Check again"
                        onClicked: vpn.refresh()
                    }

                    Copy {
                        visible: email.visible
                        text: "Email or username"
                        font.weight: Font.Medium
                    }
                    Field {
                        id: email
                        visible: vpn.stage === "login" && vpn.prompt === ""
                        Layout.fillWidth: true
                        enabled: !vpn.busy
                        inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoPredictiveText
                        Accessible.name: "Email or username"
                        onVisibleChanged: {
                            if (visible && !vpn.busy)
                                forceActiveFocus();
                        }
                        onAccepted: password.forceActiveFocus()
                    }
                    Copy {
                        visible: email.visible
                        Layout.topMargin: 4
                        text: "Password"
                        font.weight: Font.Medium
                    }
                    Field {
                        id: password
                        visible: email.visible
                        Layout.fillWidth: true
                        enabled: !vpn.busy
                        echoMode: TextInput.Password
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhHiddenText
                        Accessible.name: "Password"
                        onAccepted: root.submitLogin()
                    }
                    Action {
                        visible: email.visible
                        Layout.fillWidth: true
                        Layout.topMargin: root.loginRowGap - 5
                        Layout.preferredHeight: Math.max(36, implicitHeight)
                        primary: true
                        enabled: !vpn.busy && !!email.text.trim() && !!password.text
                        text: vpn.activeAction === "signin" ? "Signing in…" : "Sign in"
                        onClicked: root.submitLogin()
                    }
                    Copy {
                        visible: vpn.prompt !== ""
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: ({
                                token: "Enter your authenticator or recovery code.",
                                pin: "Enter your security key PIN.",
                                insert: "Insert your security key, then continue.",
                                touch: "Touch your security key to continue.",
                                key: "Waiting for your security key…",
                                verifying: "Verifying…"
                            })[vpn.prompt] || ""
                    }
                    Field {
                        id: secondFactor
                        visible: vpn.prompt === "token" || vpn.prompt === "pin"
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhHiddenText
                        placeholderText: vpn.prompt === "pin" ? "Security key PIN" : "Two-factor code"
                        Accessible.name: placeholderText
                        onVisibleChanged: {
                            if (visible)
                                forceActiveFocus();
                            else
                                clear();
                        }
                        onAccepted: if (text)
                            vpn.answer(text)
                    }
                    Action {
                        visible: secondFactor.visible || vpn.prompt === "insert"
                        Layout.fillWidth: true
                        primary: true
                        enabled: !secondFactor.visible || !!secondFactor.text
                        text: "Continue"
                        onClicked: vpn.answer(secondFactor.visible ? secondFactor.text : "")
                    }
                    Action {
                        id: totp
                        visible: ["insert", "touch", "key", "pin"].includes(vpn.prompt)
                        Layout.fillWidth: true
                        quiet: true
                        text: "Use an authenticator code"
                        onClicked: {
                            checked = true;
                            vpn.cancelSignIn();
                        }
                    }
                    Action {
                        visible: vpn.activeAction === "signin"
                        Layout.fillWidth: true
                        quiet: true
                        text: "Cancel"
                        onClicked: vpn.cancelSignIn()
                    }
                }
            }
        }

        Copy {
            id: feedback
            visible: vpn.error !== ""
            Layout.fillWidth: true
            text: vpn.error
            color: root.danger
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            font.pixelSize: root.captionSize
        }
    }

    Component {
        id: dashboard
        ColumnLayout {
            spacing: 5

            Item {
                Layout.fillWidth: true
                implicitHeight: root.bodySize + 37

                Canvas {
                    anchors.fill: parent
                    visible: vpn.connected || vpn.connection.status === "Disconnected"
                    readonly property color glow: Qt.alpha(vpn.connected ? root.mint : root.danger, vpn.connected ? 0.29 : 0.18)
                    onGlowChanged: requestPaint()
                    onVisibleChanged: if (visible)
                        requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);
                        ctx.translate(width / 2, height / 2);
                        ctx.scale(width / 2, height / 2);
                        const gradient = ctx.createRadialGradient(0, 0, 0, 0, 0, 1);
                        gradient.addColorStop(0, glow);
                        gradient.addColorStop(1, "transparent");
                        ctx.fillStyle = gradient;
                        ctx.fillRect(-1, -1, 2, 2);
                    }
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 7
                    Copy {
                        text: vpn.connected ? Icons.lock : Icons.shield
                        font.family: Icons.font
                        font.pixelSize: root.bodySize + 5
                        color: statusLabel.color
                    }
                    Copy {
                        id: statusLabel
                        text: root.connectionTitle
                        color: vpn.connected ? root.mint : (vpn.connection.status === "Disconnected" ? root.danger : root.ink)
                        font.pixelSize: root.bodySize + 6
                        font.weight: Font.DemiBold
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 5
                spacing: 9

                Copy {
                    readonly property var countryMatch: /^([A-Z]{2})(?:-FREE)?#/.exec(vpn.connection.server || "")
                    text: vpn.connected && countryMatch ? root.flag(countryMatch[1]) : Icons.lightning
                    font.family: vpn.connected && countryMatch ? Styling.defaultFont : Icons.font
                    font.pixelSize: root.bodySize + 8
                    color: root.accent
                }
                Copy {
                    readonly property var locationMatch: /^\S+ in (.+)$/.exec(vpn.connection.server || "")
                    Layout.fillWidth: true
                    text: vpn.connected ? (locationMatch ? locationMatch[1] : "VPN tunnel active") : (vpn.freePlan ? "Fastest free server" : "Automatic server selection")
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            ConnectionAction {
                Layout.fillWidth: true
            }

            Divider {
                Layout.topMargin: 6
                Layout.bottomMargin: 4
            }

            Field {
                id: search
                Layout.fillWidth: true
                placeholderText: "Search countries"
                Accessible.name: placeholderText
            }

            ListView {
                id: countryList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: {
                    const query = search.text.trim().toLowerCase();
                    return vpn.countries.filter(entry => entry.name.toLowerCase().includes(query) || entry.code.toLowerCase().includes(query));
                }
                delegate: LocationRow {
                    required property var modelData
                    width: countryList.width - 6
                    name: modelData.name
                    mark: root.flag(modelData.code)
                    glyph: Icons.caretRight
                    locked: vpn.freePlan
                    enabled: vpn.manualSelectionAvailable && !vpn.busy && !pages.busy
                    onClicked: root.showCities(modelData.name, modelData.code)
                }
                Copy {
                    anchors.centerIn: parent
                    visible: countryList.count === 0
                    color: root.muted
                    text: vpn.busy ? "Loading countries…" : (search.text ? "No matching countries" : "No countries available")
                }
            }
        }
    }

    Component {
        id: citiesPage
        ColumnLayout {
            spacing: 5
            Heading {
                Layout.fillWidth: true
                title: root.countryName
            }
            Action {
                Layout.fillWidth: true
                primary: true
                text: "Connect to " + root.countryName
                enabled: !vpn.busy && !vpn.freePlan
                onClicked: root.connectTo(root.countryCode, "", "")
            }
            Copy {
                visible: vpn.freePlan
                Layout.fillWidth: true
                text: "Choose a location with a paid plan."
                color: root.muted
            }
            ListView {
                id: cityList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: vpn.cities
                delegate: LocationRow {
                    required property var modelData
                    width: cityList.width - 6
                    name: modelData.name
                    detail: modelData.features
                    glyph: Icons.lightning
                    locked: vpn.freePlan
                    enabled: !locked && !vpn.busy
                    onClicked: root.connectTo("", modelData.name, "")
                }
                Copy {
                    anchors.centerIn: parent
                    visible: cityList.count === 0
                    color: root.muted
                    text: vpn.busy ? "Loading cities…" : "No cities available"
                }
            }
        }
    }

    Component {
        id: connectionOptionsPage
        ColumnLayout {
            spacing: 5
            Heading {
                Layout.fillWidth: true
                title: "Connection options"
            }
            Copy {
                visible: vpn.freePlan
                Layout.fillWidth: true
                text: "Server filters require a paid plan."
                color: root.muted
            }
            Repeater {
                model: [
                    {
                        key: "securecore",
                        title: "Secure Core"
                    },
                    {
                        key: "p2p",
                        title: "P2P"
                    },
                    {
                        key: "tor",
                        title: "Tor"
                    }
                ]
                Action {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.title
                    enabled: !vpn.freePlan && !vpn.busy
                    checked: root.filters.includes(modelData.key)
                    onClicked: root.toggleFilter(modelData.key)
                }
            }
            Action {
                Layout.fillWidth: true
                text: "Random"
                enabled: !vpn.freePlan && !vpn.busy
                checked: root.random
                onClicked: root.random = !root.random
            }
            Action {
                Layout.fillWidth: true
                text: "Connect by server ID"
                enabled: !vpn.freePlan && !pages.busy
                onClicked: pages.push(serverPage)
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }

    Component {
        id: serverPage
        ColumnLayout {
            spacing: 5
            Heading {
                Layout.fillWidth: true
                title: "Connect by server ID"
            }
            Field {
                id: server
                Layout.fillWidth: true
                placeholderText: "Server ID (e.g. CH#242)"
                Accessible.name: placeholderText
                onAccepted: if (serverConnect.enabled)
                    serverConnect.clicked()
            }
            Action {
                id: serverConnect
                Layout.fillWidth: true
                primary: true
                enabled: !vpn.busy && !!server.text.trim()
                text: "Connect"
                onClicked: root.connectTo("", "", server.text.trim())
            }
            Action {
                Layout.fillWidth: true
                text: "View Proton’s server list"
                onClicked: Qt.openUrlExternally("https://account.proton.me/vpn/WireGuard")
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }

    readonly property var settingLabels: ({
            "kill-switch": ["Kill switch", "Block traffic if the VPN connection drops."],
            "netshield": ["NetShield", "Block malware, ads and trackers."],
            "port-forwarding": ["Port forwarding", "Request a forwarded port on compatible P2P servers."],
            "custom-dns": ["Custom DNS", "Use your own DNS servers. Reconnect to apply."],
            "ipv6": ["IPv6", "Allow IPv6 traffic through the VPN. Reconnect to apply."],
            "vpn-accelerator": ["VPN Accelerator", "Improve VPN connection speeds."],
            "moderate-nat": ["Moderate NAT", "Enable NAT type 2 for gaming and P2P."]
        })
    readonly property var choices: ({
            "kill-switch": [
                {
                    label: "Off",
                    value: "off"
                },
                {
                    label: "Standard",
                    value: "standard"
                }
            ],
            "netshield": [
                {
                    label: "Off",
                    value: "off"
                },
                {
                    label: "Malware only",
                    value: "malware-only"
                },
                {
                    label: "Malware, ads and trackers",
                    value: "malware-ads-trackers"
                }
            ]
        })

    Component {
        id: settingsPage
        ColumnLayout {
            id: settingsView
            property bool paidExpanded: false
            readonly property int compactHeight: paidExpanded ? 0 : Math.ceil(settingsContents.implicitHeight + header.implicitHeight + headerRule.implicitHeight + root.inset * 2 + mainLayout.spacing * 2 + (feedback.visible ? feedback.implicitHeight + mainLayout.spacing : 0))
            readonly property var paidKeys: ["netshield", "port-forwarding", "custom-dns", "vpn-accelerator", "moderate-nat"]
            readonly property var settingKeys: Object.keys(vpn.settings).filter(key => key !== "anonymous-crash-reports").sort((a, b) => Object.keys(root.settingLabels).indexOf(a) - Object.keys(root.settingLabels).indexOf(b))
            readonly property var paidSettings: settingKeys.filter(key => paidKeys.includes(key) || vpn.settings[key] === "Upgrade to enable")
            readonly property string pageTitle: "Settings"
            spacing: 6
            Sheet {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    id: settingsContents
                    width: parent.width
                    spacing: 5
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: accountRow.implicitHeight + 12
                        color: "transparent"
                        RowLayout {
                            id: accountRow
                            anchors.fill: parent
                            anchors.margins: 6
                            Copy {
                                text: Icons.user
                                font.family: Icons.font
                                font.pixelSize: root.bodySize + 4
                                color: root.muted
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Copy {
                                    text: "Proton account"
                                    font.weight: Font.DemiBold
                                }
                                Copy {
                                    Layout.fillWidth: true
                                    text: vpn.account
                                    color: root.muted
                                    elide: Text.ElideMiddle
                                }
                            }
                            Action {
                                text: "Sign out"
                                textColor: root.danger
                                enabled: !vpn.busy
                                onClicked: vpn.request({
                                    action: "signout"
                                })
                            }
                        }
                    }

                    Action {
                        visible: vpn.manualSelectionAvailable
                        Layout.fillWidth: true
                        text: "Connection options"
                        onClicked: pages.push(connectionOptionsPage)
                    }

                    Copy {
                        visible: Object.keys(vpn.settings).length === 0
                        Layout.fillWidth: true
                        text: vpn.busy ? "Loading settings…" : "Settings unavailable"
                        color: root.muted
                    }
                    Action {
                        visible: Object.keys(vpn.settings).length === 0 && !vpn.busy
                        text: "Reload settings"
                        onClicked: vpn.request({
                            action: "settings"
                        })
                    }
                    Repeater {
                        model: settingsView.settingKeys.filter(key => !settingsView.paidSettings.includes(key))
                        SettingRow {
                            required property string modelData
                            Layout.fillWidth: true
                            setting: modelData
                        }
                    }
                    LocationRow {
                        visible: settingsView.paidSettings.length > 0
                        Layout.fillWidth: true
                        name: "Paid options"
                        glyph: settingsView.paidExpanded ? Icons.caretDown : Icons.caretRight
                        Accessible.description: settingsView.paidExpanded ? "Expanded" : "Collapsed"
                        onClicked: settingsView.paidExpanded = !settingsView.paidExpanded
                    }
                    Repeater {
                        model: settingsView.paidExpanded ? settingsView.paidSettings : []
                        SettingRow {
                            required property string modelData
                            Layout.fillWidth: true
                            setting: modelData
                        }
                    }
                }
            }
        }
    }

    component SettingRow: Rectangle {
        id: row
        required property string setting
        readonly property string value: vpn.settings[setting] || ""
        readonly property bool locked: value === "Upgrade to enable"
        readonly property var label: root.settingLabels[setting] || [setting, ""]
        readonly property bool dns: setting === "custom-dns"
        readonly property var items: root.choices[setting] || []
        readonly property bool toggle: setting === "kill-switch" || (!!root.settingLabels[setting] && !dns && !items.length)
        readonly property bool editable: !vpn.busy && !locked && (setting !== "kill-switch" || vpn.connection.status === "Disconnected")
        property bool editing: false

        function setValue(nextValue, dnsValue) {
            vpn.request({
                action: "set",
                key: setting,
                value: nextValue,
                dns: dnsValue || ""
            });
        }

        implicitHeight: contents.implicitHeight + 12
        opacity: locked ? 0.52 : 1
        color: "transparent"

        ColumnLayout {
            id: contents
            anchors.fill: parent
            anchors.margins: 6
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Copy {
                    text: row.setting === "kill-switch" ? Icons.shield : (row.setting === "vpn-accelerator" ? Icons.lightning : (row.setting === "custom-dns" || row.setting === "ipv6" ? Icons.globe : Icons.gear))
                    font.family: Icons.font
                    font.pixelSize: root.bodySize + 4
                    color: root.muted
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Copy {
                        text: row.label[0]
                        font.weight: Font.DemiBold
                    }
                    Copy {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: row.setting === "kill-switch" && vpn.connected ? "Disconnect before changing this setting." : row.label[1]
                        wrapMode: Text.WordWrap
                        color: root.muted
                        font.pixelSize: root.captionSize
                    }
                }
                Action {
                    visible: !row.locked && (row.dns || !row.toggle)
                    text: row.dns ? (row.value.startsWith("on") ? "On · Edit" : "Off · Edit") : (row.items.find(option => option.value === row.value)?.label || row.value)
                    Layout.maximumWidth: 154
                    enabled: row.editable
                    onClicked: {
                        row.editing = !row.editing;
                        if (row.editing && !row.dns && !row.items.length) {
                            vpn.request({
                                action: "setting-help",
                                key: row.setting
                            });
                        }
                    }
                }
                Controls.Switch {
                    id: settingSwitch
                    visible: row.locked || row.toggle
                    enabled: row.editable
                    checked: row.value === "on" || row.value === "standard"
                    checkable: false
                    Accessible.name: row.label[0] + (row.locked ? ", requires a paid plan" : "")
                    padding: 3
                    indicator: Rectangle {
                        implicitWidth: 40
                        implicitHeight: 22
                        x: settingSwitch.leftPadding
                        y: (settingSwitch.height - height) / 2
                        radius: height / 2
                        color: settingSwitch.checked ? root.mint : Colors.surfaceBright
                        border.color: settingSwitch.visualFocus ? root.accent : root.edge
                        Rectangle {
                            width: 14
                            height: width
                            radius: width / 2
                            x: settingSwitch.checked ? parent.width - width - 4 : 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: settingSwitch.checked ? Colors.overGreen : root.muted
                            Behavior on x {
                                NumberAnimation {
                                    duration: Config.animDuration
                                }
                            }
                        }
                    }
                    onClicked: row.setValue(checked ? "off" : (row.setting === "kill-switch" ? "standard" : "on"))
                }
            }

            ColumnLayout {
                visible: row.editing && !row.locked
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: row.editing ? row.items : []
                    Action {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.label
                        checked: modelData.value === row.value
                        enabled: row.editable
                        onClicked: {
                            row.editing = false;
                            row.setValue(modelData.value);
                        }
                    }
                }
                Copy {
                    visible: row.dns && row.value.startsWith("on")
                    Layout.fillWidth: true
                    text: row.value
                    color: root.muted
                    wrapMode: Text.Wrap
                }
                Copy {
                    visible: !row.dns && !row.items.length && !!vpn.settingHelp[row.setting]
                    Layout.fillWidth: true
                    text: vpn.settingHelp[row.setting] || ""
                    color: root.muted
                    wrapMode: Text.Wrap
                }
                Field {
                    id: customValue
                    visible: row.dns || !row.items.length
                    Layout.fillWidth: true
                    placeholderText: row.dns ? "DNS IPs separated by commas" : "Setting value"
                    Accessible.name: placeholderText
                }
                Action {
                    visible: customValue.visible
                    Layout.fillWidth: true
                    text: row.dns ? "Enable custom DNS" : "Apply"
                    enabled: row.editable && !!customValue.text.trim()
                    onClicked: {
                        row.setValue(row.dns ? "on" : customValue.text.trim(), customValue.text.trim());
                        row.editing = false;
                    }
                }
                Action {
                    visible: row.dns && row.value.startsWith("on")
                    Layout.fillWidth: true
                    text: "Disable custom DNS"
                    enabled: row.editable
                    onClicked: {
                        row.setValue("off");
                        row.editing = false;
                    }
                }
            }
        }
    }
}
