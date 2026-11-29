pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property int consumers: 0
    readonly property int bandsPerChannel: 96
    property var bands: []

    function receiveFrame(line) {
        if (!/^(?:\d+;)*\d+$/.test(line))
            return;
        const values = line.split(";");
        if (values.length !== 2 * bandsPerChannel)
            return;

        const peaks = [];
        for (let index = 0; index < bandsPerChannel; index++) {
            const left = Number(values[bandsPerChannel - 1 - index]);
            const right = Number(values[bandsPerChannel + index]);
            peaks.push(Math.min(1, Math.max(left, right) / 1000));
        }
        if (peaks.some(level => level > 0))
            bands = peaks;
        else if (bands.length > 0)
            bands = [];
    }

    readonly property Process analyzer: Process {
        running: root.consumers > 0
        command: ["python3", decodeURIComponent(Qt.resolvedUrl("../../../scripts/notch_spectrum.py").toString().replace(/^file:\/\//, ""))]
        stdout: SplitParser {
            onRead: line => root.receiveFrame(line)
        }
        onExited: root.bands = []
    }
}
