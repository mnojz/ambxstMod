pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.services
import qs.modules.theme

Item {
    id: root

    required property bool playing
    readonly property var levels: playing ? NotchSpectrum.bands : []
    readonly property color bassColor: Colors.primary
    readonly property color midColor: Colors.secondary
    readonly property color trebleColor: Colors.tertiary
    readonly property color baselineColor: Colors.overBackground
    readonly property real volumeScale: {
        if (!Audio.ready)
            return 1;
        if (Audio.sink?.audio?.muted || Audio.value <= 0)
            return 0;
        return 0.60 + 0.52 * Math.min(1, Audio.value);
    }

    Loader {
        active: root.visible && root.playing
        sourceComponent: QtObject {
            Component.onCompleted: NotchSpectrum.consumers++
            Component.onDestruction: NotchSpectrum.consumers--
        }
    }

    onLevelsChanged: graph.requestPaint()
    onBassColorChanged: graph.requestPaint()
    onMidColorChanged: graph.requestPaint()
    onTrebleColorChanged: graph.requestPaint()
    onVolumeScaleChanged: graph.requestPaint()

    Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: 2
        radius: height / 2
        color: root.baselineColor
    }

    Canvas {
        id: graph
        anchors.fill: parent
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        function trace(ctx, amplitudes, step, center, direction) {
            for (let index = 1; index < amplitudes.length; index++) {
                const x = index * step;
                const y = center + direction * amplitudes[index];
                const next = Math.min(index + 1, amplitudes.length - 1);
                ctx.quadraticCurveTo(x, y, (index + next) * step / 2,
                                     center + direction * (amplitudes[index] + amplitudes[next]) / 2);
            }
        }

        function fillLayer(ctx, amplitudes, step, center, color) {
            ctx.beginPath();
            ctx.moveTo(0, center);
            trace(ctx, amplitudes, step, center, -1);
            // The left and right halves share the same samples.
            ctx.translate(width, 0);
            ctx.scale(-1, 1);
            trace(ctx, amplitudes, step, center, 1);
            ctx.resetTransform();
            ctx.closePath();
            ctx.fillStyle = color;
            ctx.fill();
        }

        function blend(position, start, end) {
            const t = Math.max(0, Math.min(1, (position - start) / (end - start)));
            return t * t * (3 - 2 * t);
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 2 || root.levels.length === 0 || root.volumeScale === 0)
                return;

            const center = height / 2;
            const segments = 32;
            const step = width / segments;
            const samplesPerPoint = NotchSpectrum.bandsPerChannel / (segments / 2);
            const bass = [0];
            const bassAndMids = [0];
            const fullSpectrum = [0];
            for (let index = 1; index < segments; index++) {
                const distance = Math.abs(index - segments / 2);
                const start = distance * samplesPerPoint;
                let peak = 0;
                for (let band = start; band < start + samplesPerPoint; band++)
                    peak = Math.max(peak, root.levels[band] ?? 0);
                const position = distance / (segments / 2);
                const displayLevel = Math.min(1, Math.pow(peak, 0.72) * root.volumeScale);
                const amplitude = displayLevel * (center - 1);
                // Crossfade the thickness of neighboring ranges at their boundaries.
                bass.push(amplitude * (1 - blend(position, 0.16, 0.29)));
                bassAndMids.push(amplitude * (1 - blend(position, 0.48, 0.64)));
                fullSpectrum.push(amplitude);
            }
            bass.push(0);
            bassAndMids.push(0);
            fullSpectrum.push(0);
            // Draw outer layers first so the solid fills never add to the overall height.
            fillLayer(ctx, fullSpectrum, step, center, root.trebleColor);
            fillLayer(ctx, bassAndMids, step, center, root.midColor);
            fillLayer(ctx, bass, step, center, root.bassColor);
        }
    }
}
