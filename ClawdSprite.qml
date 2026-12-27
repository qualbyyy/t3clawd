pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: sprite
    property string activity: "idle"
    property bool facingRight: true
    property int frame: 0

    readonly property int frameCount: activity === "wave" ? 17
        : activity === "work" || activity === "walk" ? 16 : 12
    readonly property int frameOffset: activity === "work" ? 17 : activity === "walk" ? 4 : 0
    readonly property int atlasFrameCount: activity === "work" ? 43 : frameCount + frameOffset
    readonly property bool animated: ["work", "wave", "walk", "dizzy", "sleep", "dance", "love"].includes(activity)
    readonly property bool closedEyes: activity === "sleep" || activity === "dizzy"
    readonly property int cellWidth: activity === "work" ? 34 : activity === "wave" ? 30 : 24
    readonly property int cellHeight: activity === "work" ? 23 : activity === "wave" ? 22 : 17
    readonly property url atlas: activity === "work" ? "clawd-laptop.png"
        : activity === "wave" ? "clawd-wave.png"
        : activity === "walk" || activity === "dance" ? "clawd-walk.png" : ""
    onActivityChanged: frame = 0

    Timer {
        interval: sprite.activity === "sleep" ? 250 : 82
        running: sprite.animated
        repeat: true
        onTriggered: {
            if (sprite.activity !== "wave" || sprite.frame < sprite.frameCount - 1)
                sprite.frame = (sprite.frame + 1) % sprite.frameCount;
        }
    }

    Image {
        id: idle
        anchors.fill: parent
        source: "clawd-still.png"
        smooth: false
        visible: sprite.atlas.toString() === ""
    }

    Item {
        width: sprite.cellWidth * 3
        height: sprite.cellHeight * 3
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        visible: !idle.visible
        clip: true

        Image {
            width: parent.width
            height: parent.height * sprite.atlasFrameCount
            y: -parent.height * (sprite.frame + sprite.frameOffset)
            source: sprite.atlas
            smooth: false
            mirror: sprite.activity === "wave" ? sprite.facingRight
                : (sprite.activity === "walk" || sprite.activity === "dance") && !sprite.facingRight
        }
    }

    Repeater {
        model: [18, 48]
        delegate: Item {
            required property int modelData
            x: modelData
            y: 9
            width: 6
            height: 6
            visible: sprite.closedEyes

            Rectangle { anchors.fill: parent; color: "#d97757" }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 3; color: "#241714" }
        }
    }

    Text {
        x: 53
        y: -6 - sprite.frame % 5 * 2
        visible: sprite.activity === "sleep"
        text: "z"
        color: "#f7c391"
        style: Text.Outline
        styleColor: "#2a211e"
        font.family: "monospace"
        font.pixelSize: 14
        font.bold: true
    }

    Text {
        x: 30
        y: -8 - sprite.frame % 6 * 2
        visible: sprite.activity === "love"
        text: "♥"
        color: "#ff7c94"
        style: Text.Outline
        styleColor: "#2a211e"
        font.pixelSize: 14
        font.bold: true
    }

    Text {
        x: 49
        y: -6 - sprite.frame % 4 * 2
        visible: sprite.activity === "dance"
        text: "♪"
        color: "#ffd38c"
        style: Text.Outline
        styleColor: "#2a211e"
        font.pixelSize: 14
        font.bold: true
    }

    Repeater {
        model: 3
        delegate: Rectangle {
            required property int index
            readonly property real angle: (sprite.frame + index * 4) * Math.PI / 6
            x: Math.round(34 + Math.cos(angle) * 21)
            y: Math.round(-3 + Math.sin(angle) * 5)
            visible: sprite.activity === "dizzy"
            width: 4
            height: 4
            rotation: 45
            color: "#ffd38c"
            border.color: "#4d3021"
        }
    }
}
