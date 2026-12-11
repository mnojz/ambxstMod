pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property var tasks: []
    property Item editor: null
    property bool ready: false
    property bool saved: true
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")

    // Compare calendar dates in UTC so 23- and 25-hour local days count as one.
    function dayNumber(date: string): real {
        if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || date.startsWith("0000"))
            return NaN;
        const utc = new Date(date + "T00:00:00Z");
        if (isNaN(utc.getTime()) || utc.toISOString().slice(0, 10) !== date)
            return NaN;
        return utc.getTime() / 86400000;
    }

    function add(name: string, date: string): void {
        const next = root.tasks.concat({name: name, date: date, day: root.dayNumber(date)});
        next.sort((a, b) => a.day - b.day);
        root.tasks = next;
        root.persist();
    }

    function remove(index: int): void {
        const next = root.tasks.slice();
        next.splice(index, 1);
        root.tasks = next;
        root.persist();
    }

    function persist(): void {
        file.setText(JSON.stringify(root.tasks.map(task => ({name: task.name, date: task.date}))));
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    FileView {
        id: file
        path: Config.configDir + "/countdown.json"
        printErrors: false
        blockWrites: true
        atomicWrites: true

        onLoaded: {
            try {
                const entries = JSON.parse(file.text());
                if (!Array.isArray(entries))
                    return;
                root.tasks = entries.map(task => {
                    if (!task || typeof task.name !== "string" || !task.name.trim()
                            || typeof task.date !== "string")
                        throw new Error("Invalid Countdown task");
                    const day = root.dayNumber(task.date);
                    if (isNaN(day))
                        throw new Error("Invalid Countdown date");
                    return {name: task.name, date: task.date, day: day};
                }).sort((a, b) => a.day - b.day);
                root.ready = true;
            } catch (error) {
                console.warn("Countdown could not read saved tasks:", error);
            }
        }
        onLoadFailed: error => root.ready = error === FileViewError.FileNotFound
        onSaved: root.saved = true
        onSaveFailed: root.saved = false
    }
}
