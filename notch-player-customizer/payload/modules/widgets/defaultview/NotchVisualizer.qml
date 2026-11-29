pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.theme

Item {
    id: root

    required property bool playing
    readonly property int barsPerSide: 16
    readonly property real spacing: width / (2 * barsPerSide)
    readonly property var levels: playing ? NotchSpectrum.bands : []

    function bandPeak(index) {
        const bandsPerBar = NotchSpectrum.bandsPerChannel / barsPerSide;
        const start = index * bandsPerBar;
        let peak = 0;
        for (let band = start; band < start + bandsPerBar; band++)
            peak = Math.max(peak, levels[band] ?? 0);
        return peak;
    }

    Loader {
        active: root.visible && root.playing
        sourceComponent: QtObject {
            Component.onCompleted: NotchSpectrum.consumers++
            Component.onDestruction: NotchSpectrum.consumers--
        }
    }

    Repeater {
        model: 2 * root.barsPerSide

        Rectangle {
            required property int index
            readonly property int band: index < root.barsPerSide
                ? root.barsPerSide - 1 - index : index - root.barsPerSide
            readonly property real level: root.bandPeak(band)
            x: (index + 0.5) * root.spacing - width / 2
            y: (root.height - height) / 2
            width: Math.min(3, root.spacing * 0.55)
            height: Math.max(width, level * root.height)
            radius: width / 2
            color: Colors.overBackground
            opacity: 0.55 + 0.45 * level
        }
    }
}
