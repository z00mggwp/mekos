import QtQuick 2.15

Rectangle {
    color: "#221a2c"
    function onActivate() {}
    function onLeave() {}
    Image {
        anchors.fill: parent
        source: "welcome.png"
        fillMode: Image.PreserveAspectCrop
    }
}
