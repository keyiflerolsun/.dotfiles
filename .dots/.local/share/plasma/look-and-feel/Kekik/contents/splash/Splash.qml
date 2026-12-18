import QtQuick 2.5
import QtQuick.Window 2.2


Image {
    id: root
    source: "../../../../../wallpapers/Kekik/contents/images/1920x1080.png"
    fillMode: Image.PreserveAspectCrop

    property int stage

    onStageChanged: {
        if (stage == 1) {
            introAnimation.running = true
        }
    }


    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        TextMetrics {
            id: units
            text: "M"
            property int gridUnit: boundingRect.height
            property int largeSpacing: units.gridUnit
            property int smallSpacing: Math.max(2, gridUnit/4)
        }

        Image {
            id: logo
            property real size: units.gridUnit * 2.5

            // Görselin ortası dünya, Ay ve astronotla dolu; logo ile çizgi alttaki koyu şeritte durur
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: ray.top
            anchors.bottomMargin: units.gridUnit

            source: "images/logo.svg"

            sourceSize.width: size * Screen.devicePixelRatio
            width: size
            sourceSize.height: size * Screen.devicePixelRatio
            height: size
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        // Aşama ilerlemesi: KSplash 1–6 aşama bildirir; çizgi aşamayla dolar
        Rectangle {
            id: ray
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.045
            anchors.horizontalCenter: parent.horizontalCenter
            width: units.gridUnit * 9
            height: 3
            radius: 1.5
            color: Qt.rgba(1, 1, 1, 0.12)

            Rectangle {
                height: parent.height
                radius: parent.radius
                color: "#78aae6"
                width: parent.width * Math.min(root.stage, 6) / 6
                Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
            }
        }

    }

    OpacityAnimator {
        id: introAnimation
        running: false
        target: content
        from: 0
        to: 1
        duration: 1000
        easing.type: Easing.InOutQuad
    }
}
