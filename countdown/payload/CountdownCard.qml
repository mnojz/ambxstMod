pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import QtQuick.Effects
import qs.config
import qs.modules.components
import qs.modules.theme
import "../../../mods/mnojz.countdown"

StyledRect {
    id: root

    required property bool popupOpen
    property string screenName: ""
    property bool adding: false
    readonly property real todayNumber: CountdownStore.dayNumber(CountdownStore.today)
    readonly property int rowHeight: Math.max(34, Config.theme.fontSize + 16)

    variant: "popup"
    radius: Styling.radius(8)
    height: content.implicitHeight + 24

    onPopupOpenChanged: {
        if (!root.popupOpen)
            root.adding = false;
    }

    onAddingChanged: {
        if (root.adding)
            CountdownStore.editor = root;
        else if (CountdownStore.editor === root)
            CountdownStore.editor = null;
    }

    readonly property string enteredDate: yearInput.text.padStart(4, "0") + "-"
        + monthInput.text.padStart(2, "0") + "-" + dayInput.text.padStart(2, "0")

    function save(): void {
        if (!saveButton.enabled)
            return;
        CountdownStore.add(taskName.text.trim(), root.enteredDate);
        root.adding = false;
        addButton.forceActiveFocus();
    }

    component CardButton: Controls.Button {
        id: button
        property bool accent: false
        property string variant: accent ? "primary" : "pane"
        implicitHeight: 32
        font.family: Config.theme.font
        font.pixelSize: Config.theme.fontSize
        opacity: enabled ? 1 : 0.5

        background: StyledRect {
            id: fill
            variant: button.variant
            radius: Styling.radius(-4)

            Rectangle {
                anchors.fill: parent
                radius: fill.radius
                color: fill.item
                opacity: button.down ? 0.2 : (button.hovered || button.activeFocus ? 0.12 : 0)
            }
        }

        contentItem: Text {
            text: button.text
            font: button.font
            color: Styling.srItem(button.variant)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    component FieldLabel: Text {
        color: Colors.overBackground
        font.family: Config.theme.font
        font.pixelSize: Config.theme.fontSize
    }

    component TaskField: Controls.TextField {
        id: field
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        leftPadding: 9
        rightPadding: 9
        topPadding: 0
        bottomPadding: 0
        verticalAlignment: TextInput.AlignVCenter
        color: Colors.overBackground
        selectionColor: Styling.srItem("overprimary")
        selectedTextColor: Styling.srItem("primary")
        font.family: Config.theme.font
        font.pixelSize: Config.theme.fontSize
        background: StyledRect {
            variant: "pane"
            radius: Styling.radius(-4)
        }
        Keys.onEscapePressed: root.adding = false
    }

    ColumnLayout {
        id: content
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        spacing: 8

        Text {
            Layout.leftMargin: 5
            text: qsTr("Countdown")
            color: Colors.outline
            font.family: Config.theme.font
            font.pixelSize: Config.theme.fontSize
        }

        Text {
            Layout.fillWidth: true
            visible: !CountdownStore.ready || !CountdownStore.saved
            text: CountdownStore.ready ? qsTr("Could not save countdown tasks.") : qsTr("Could not load countdown tasks.")
            wrapMode: Text.Wrap
            color: Colors.overBackground
            font.family: Config.theme.font
            font.pixelSize: Config.theme.fontSize
        }

        Item {
            visible: !root.adding
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(addButton.implicitHeight,
                Math.min(taskList.count, 4) * (root.rowHeight + taskList.spacing) - taskList.spacing)

            Text {
                anchors.left: parent.left
                anchors.right: addButton.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                visible: CountdownStore.ready && taskList.count === 0
                elide: Text.ElideRight
                text: qsTr("No countdown tasks")
                color: Colors.overBackground
                font.family: Config.theme.font
                font.pixelSize: Config.theme.fontSize
            }

            ListView {
                id: taskList
                anchors.fill: parent
                visible: count > 0
                clip: true
                spacing: 5
                snapMode: ListView.SnapToItem
                boundsBehavior: Flickable.StopAtBounds
                model: CountdownStore.tasks

                Controls.ScrollBar.vertical: Controls.ScrollBar {}

                delegate: RowLayout {
                    id: taskRow
                    required property int index
                    required property var modelData
                    readonly property int days: Math.max(0, modelData.day - root.todayNumber)

                    width: taskList.width - (taskList.count > 4 ? 12 : 0)
                    height: root.rowHeight
                    spacing: 10

                    CardButton {
                        id: badge
                        readonly property bool showingRemove: hovered || activeFocus
                        readonly property int countFontSize: Config.theme.fontSize + 2
                        variant: showingRemove ? "error" : "primary"
                        Layout.preferredWidth: Math.max(root.rowHeight, badgeMetrics.advanceWidth + 12)
                        Layout.fillHeight: true
                        padding: 0
                        text: showingRemove ? "×" : String(taskRow.days)
                        font.pixelSize: countFontSize * (showingRemove ? 2 : 1)
                        font.bold: true
                        Accessible.name: qsTr("Remove %1").arg(taskRow.modelData.name)
                        Accessible.description: qsTr("%n day(s) remaining", "", taskRow.days)
                        onClicked: CountdownStore.remove(taskRow.index)

                        TextMetrics {
                            id: badgeMetrics
                            font.family: badge.font.family
                            font.bold: true
                            font.pixelSize: badge.countFontSize
                            text: String(taskRow.days)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: taskRow.modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Colors.overBackground
                        font.family: Config.theme.font
                        font.pixelSize: Config.theme.fontSize

                        HoverHandler { id: taskHover }
                        StyledToolTip {
                            visible: taskHover.hovered
                            tooltipText: taskRow.modelData.date
                        }
                    }
                }
            }

            CardButton {
                id: addButton
                enabled: CountdownStore.ready
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                z: 1
                width: 34
                text: "+"
                font.pixelSize: Config.theme.fontSize + 8
                Accessible.name: qsTr("Add countdown task")
                accent: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: root.solidColor
                    shadowOpacity: 0.9
                    shadowBlur: 0.65
                    shadowVerticalOffset: 2
                }
                onClicked: {
                    const date = CountdownStore.today.split("-");
                    taskName.clear();
                    yearInput.text = date[0];
                    monthInput.text = date[1];
                    dayInput.text = date[2];
                    root.adding = true;
                    taskName.forceActiveFocus();
                }
            }

        }

        ColumnLayout {
            visible: root.adding
            Layout.fillWidth: true
            spacing: 6

            FieldLabel { text: qsTr("Task name") }

            TaskField {
                id: taskName
                Accessible.name: qsTr("Task name")
                onAccepted: yearInput.forceActiveFocus()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 4
                    spacing: 4
                    FieldLabel { text: qsTr("Year") }
                    TaskField {
                        id: yearInput
                        Accessible.name: qsTr("Year")
                        maximumLength: 4
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: IntValidator { bottom: 1; top: 9999 }
                        onAccepted: monthInput.forceActiveFocus()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 3
                    spacing: 4
                    FieldLabel { text: qsTr("Month") }
                    TaskField {
                        id: monthInput
                        Accessible.name: qsTr("Month")
                        maximumLength: 2
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: IntValidator { bottom: 1; top: 12 }
                        onAccepted: dayInput.forceActiveFocus()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 3
                    spacing: 4
                    FieldLabel { text: qsTr("Day") }
                    TaskField {
                        id: dayInput
                        Accessible.name: qsTr("Day")
                        maximumLength: 2
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: IntValidator { bottom: 1; top: 31 }
                        onAccepted: root.save()
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight

                CardButton {
                    text: qsTr("Cancel")
                    onClicked: {
                        root.adding = false;
                        addButton.forceActiveFocus();
                    }
                }

                CardButton {
                    id: saveButton
                    text: qsTr("Add task")
                    accent: true
                    enabled: CountdownStore.ready && taskName.text.trim().length > 0
                        && yearInput.acceptableInput && monthInput.acceptableInput && dayInput.acceptableInput
                        && !isNaN(CountdownStore.dayNumber(root.enteredDate))
                    onClicked: root.save()
                }
            }
        }
    }
}
