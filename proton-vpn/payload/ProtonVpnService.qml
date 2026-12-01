pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string helper: decodeURIComponent(Qt.resolvedUrl("proton_bridge.py").toString().replace(/^file:\/\//, ""))
    property string stage: "checking"
    property string account: ""
    property string distro: ""
    property string installGuide: ""
    property bool canInstall: false
    property var connection: ({})
    readonly property bool connected: connection.status === "Connected"
    readonly property bool freePlan: Object.values(settings).includes("Upgrade to enable")
    readonly property bool manualSelectionAvailable: Object.keys(settings).length > 0 && !freePlan
    property var countries: []
    property var cities: []
    property var settings: ({})
    property var settingHelp: ({})
    property string error: ""
    property string notice: ""
    property string prompt: ""
    property string activeAction: ""
    property bool polling: false
    property bool probePending: false
    readonly property bool busy: activeAction !== ""
    property var nextActions: []

    function resetAccount() {
        account = "";
        connection = {};
        countries = [];
        cities = [];
        settings = {};
    }

    function refresh() {
        if (busy) {
            if (polling)
                probePending = true;
            return;
        }
        if (stage !== "ready" && stage !== "login")
            stage = "checking";
        request({
            action: "probe"
        });
    }

    function request(payload) {
        if (busy)
            return;
        error = "";
        notice = "";
        nextActions = [];
        start(payload);
    }

    function start(payload) {
        polling = !!payload.poll;
        activeAction = payload.action;
        prompt = "";
        bridge.requestLine = JSON.stringify(payload) + "\n";
        bridge.response = null;
        bridge.running = true;
    }

    function answer(value) {
        bridge.write(JSON.stringify({
            answer: value
        }) + "\n");
        prompt = "verifying";
        error = "";
    }

    function cancelSignIn() {
        if (activeAction === "signin")
            bridge.write('{"cancel":true}\n');
        prompt = "";
    }

    function receive(line) {
        let message;
        try {
            message = JSON.parse(line);
        } catch (error) {
            return;
        }
        if (message.prompt) {
            prompt = message.prompt;
            if (message.invalid)
                error = "Invalid two-factor code. Try again.";
        } else {
            bridge.response = message;
        }
    }

    function followUp(actions) {
        nextActions = actions.map(action => ({
                    action: action
                }));
    }

    function finish(action, message) {
        prompt = "";
        if (message.error) {
            if (!polling)
                error = message.error;
            if (action === "probe") {
                resetAccount();
                stage = "unavailable";
            }
            if (action === "status")
                connection = {};
            if (action === "connect" || action === "disconnect" || action === "signout")
                followUp(["status"]);
            if (action === "set")
                followUp(["settings", "status"]);
            if (action === "signin" && message.error.includes("Already signed in"))
                followUp(["probe"]);
            return;
        }

        const data = message.result;
        switch (action) {
        case "probe":
            if (!data.installed) {
                resetAccount();
                distro = data.distro;
                installGuide = data.guide;
                canInstall = data.canInstall;
                stage = "missing";
                return;
            }
            if (account !== data.account)
                resetAccount();
            account = data.account;
            stage = account ? "ready" : "login";
            if (account)
                followUp(["status", "settings"]);
            break;
        case "install":
            followUp(["probe"]);
            break;
        case "signin":
            error = "";
            account = data.account;
            stage = "ready";
            followUp(["status", "settings"]);
            break;
        case "signout":
            resetAccount();
            connection = {
                status: "Disconnected"
            };
            stage = "login";
            break;
        case "status":
            connection = data.connection;
            break;
        case "countries":
            countries = data.countries;
            break;
        case "cities":
            cities = data.cities;
            break;
        case "settings":
            settings = data.settings;
            if (freePlan)
                countries = [];
            else if (manualSelectionAvailable && !countries.length)
                nextActions = nextActions.concat([
                    {
                        action: "countries"
                    }
                ]);
            break;
        case "setting-help":
            settingHelp = Object.assign({}, settingHelp, {
                [data.setting]: data.help
            });
            break;
        case "set":
            notice = data.notice;
            followUp(["settings", "status"]);
            break;
        case "connect":
        case "disconnect":
            notice = data.notice;
            followUp(["status"]);
            break;
        }
    }

    Process {
        id: bridge
        command: ["python3", root.helper]
        stdinEnabled: true
        property string requestLine: ""
        property var response: null
        stdout: SplitParser {
            onRead: line => root.receive(line)
        }
        onStarted: {
            bridge.write(bridge.requestLine);
            bridge.requestLine = "";
        }
        onExited: {
            const action = root.activeAction;
            root.finish(action, bridge.response || {
                error: "Could not start the Proton VPN helper."
            });
            bridge.response = null;
            if (root.nextActions.length) {
                const next = root.nextActions[0];
                root.nextActions = root.nextActions.slice(1);
                Qt.callLater(() => root.start(next));
            } else {
                root.activeAction = "";
                if (root.probePending) {
                    root.probePending = false;
                    Qt.callLater(root.refresh);
                }
            }
        }
    }

    Timer {
        interval: 20000
        repeat: true
        running: root.stage !== "missing"
        triggeredOnStart: true
        onTriggered: {
            if (!root.busy)
                root.start({
                    action: "status",
                    poll: true
                });
        }
    }
}
