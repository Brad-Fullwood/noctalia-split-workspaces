import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import qs.Commons
import qs.Services.Compositor
import qs.Widgets

// Hover panel for one workspace. Cards stay on a single horizontal strip;
// workspaces with more windows than fit can be scrolled with the wheel,
// trackpad, or pointer drag.
PopupWindow {
  id: root

  property var anchorItem: null
  property ShellScreen targetScreen: null
  property int workspaceId: -1
  property int workspaceIndex: -1
  property var windows: []
  property bool anchorHovered: false
  property bool livePreviews: false
  property int showDelay: 300

  readonly property string barPosition: Settings.getBarPositionForScreen(targetScreen?.name)
  readonly property real popupMargin: Style.marginS
  readonly property bool popupHovered: popupHover.hovered
  readonly property int maxVisibleCards: 4
  readonly property int visibleCardCount: Math.max(1, Math.min(windows.length, maxVisibleCards))
  readonly property real cardWidth: 236
  readonly property real cardHeight: 190
  readonly property real desiredWidth: visibleCardCount * cardWidth
                                       + Math.max(0, visibleCardCount - 1) * Style.marginS
                                       + Style.margin2M
  readonly property real availableWidth: targetScreen
                                         ? Math.max(380, targetScreen.width - Style.margin2L)
                                         : 1000

  implicitWidth: Math.min(availableWidth, Math.max(380, desiredWidth))
  implicitHeight: previewColumn.implicitHeight + Style.margin2M
  visible: false
  color: "transparent"

  anchor.item: anchorItem
  anchor.rect.x: {
    if (!anchorItem || !targetScreen)
      return 0;

    if (barPosition === "right")
      return -(implicitWidth + popupMargin);
    if (barPosition === "left")
      return anchorItem.width + popupMargin;

    const global = anchorItem.mapToGlobal(0, 0);
    var wanted = anchorItem.width / 2 - implicitWidth / 2;
    const popupScreenX = global.x + wanted;
    const leftLimit = targetScreen.x + Style.marginM;
    const rightLimit = targetScreen.x + targetScreen.width - Style.marginM;
    if (popupScreenX < leftLimit)
      wanted += leftLimit - popupScreenX;
    else if (popupScreenX + implicitWidth > rightLimit)
      wanted -= popupScreenX + implicitWidth - rightLimit;
    return wanted;
  }
  anchor.rect.y: {
    if (!anchorItem)
      return 0;
    if (barPosition === "bottom")
      return -(implicitHeight + popupMargin);
    if (barPosition === "top")
      return anchorItem.height + popupMargin;
    return anchorItem.height / 2 - implicitHeight / 2;
  }

  Timer {
    id: showTimer
    interval: root.showDelay
    repeat: false
    onTriggered: {
      if (!root.anchorHovered || !root.anchorItem)
        return;
      root.visible = true;
      Qt.callLater(() => root.anchor.updateAnchor());
    }
  }

  Timer {
    id: hideTimer
    interval: 180
    repeat: false
    onTriggered: {
      if (!root.anchorHovered && !root.popupHovered)
        root.close();
    }
  }

  function showFor(item, itemScreen, workspace, workspaceWindows) {
    hideTimer.stop();
    anchorItem = item;
    targetScreen = itemScreen;
    workspaceId = workspace.id;
    workspaceIndex = workspace.idx;
    windows = workspaceWindows || [];
    anchorHovered = true;
    previewFlick.contentX = 0;

    if (visible) {
      Qt.callLater(() => root.anchor.updateAnchor());
    } else {
      showTimer.restart();
    }
  }

  function leaveAnchor(item) {
    if (anchorItem !== item)
      return;
    anchorHovered = false;
    showTimer.stop();
    hideTimer.restart();
  }

  function refresh() {
    if (workspaceId >= 0)
      windows = CompositorService.getWindowsForWorkspace(workspaceId);
  }

  // CompositorService owns the workspace mapping, while ScreencopyView needs
  // Quickshell's foreign-toplevel object. Match the two views of each window.
  function findToplevel(windowData) {
    const all = ToplevelManager.toplevels?.values || [];
    const wantedApp = (windowData?.appId || "").toLowerCase();
    const wantedTitle = windowData?.title || "";

    for (var i = 0; i < all.length; i++) {
      const candidate = all[i];
      if ((candidate.appId || "").toLowerCase() === wantedApp &&
          (candidate.title || "") === wantedTitle)
        return candidate;
    }
    for (var j = 0; j < all.length; j++) {
      if ((all[j].title || "") === wantedTitle)
        return all[j];
    }
    for (var k = 0; k < all.length; k++) {
      if ((all[k].appId || "").toLowerCase() === wantedApp)
        return all[k];
    }
    return null;
  }

  function close() {
    showTimer.stop();
    hideTimer.stop();
    visible = false;
    anchorHovered = false;
  }

  Rectangle {
    anchors.fill: parent
    color: Color.mSurface
    border.color: Color.mOutline
    border.width: Style.borderS
    radius: Style.radiusM

    HoverHandler {
      id: popupHover
      onHoveredChanged: {
        if (hovered) {
          hideTimer.stop();
        } else if (!root.anchorHovered) {
          hideTimer.restart();
        }
      }
    }

    ColumnLayout {
      id: previewColumn
      anchors.fill: parent
      anchors.margins: Style.marginM
      spacing: Style.marginXS

      NText {
        Layout.fillWidth: true
        text: "Workspace " + root.workspaceIndex
        pointSize: Style.fontSizeS
        font.weight: Font.Bold
        color: Color.mOnSurface
        elide: Text.ElideRight
      }

      NText {
        Layout.fillWidth: true
        visible: root.windows.length === 0
        text: "No open windows"
        pointSize: Style.fontSizeS
        color: Color.mOnSurfaceVariant
      }

      Flickable {
        id: previewFlick
        Layout.fillWidth: true
        Layout.preferredHeight: root.cardHeight + (interactive ? Style.marginS : 0)
        visible: root.windows.length > 0
        contentWidth: previewRow.implicitWidth
        contentHeight: root.cardHeight
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentWidth > width
        clip: true

        WheelHandler {
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          onWheel: function (event) {
            const delta = event.pixelDelta.y !== 0
                          ? event.pixelDelta.y
                          : (event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x);
            const maximum = Math.max(0, previewFlick.contentWidth - previewFlick.width);
            previewFlick.contentX = Math.max(0, Math.min(maximum, previewFlick.contentX - delta));
            event.accepted = true;
          }
        }

        ScrollBar.horizontal: ScrollBar {
          policy: ScrollBar.AsNeeded
          interactive: true
        }

        Row {
          id: previewRow
          height: root.cardHeight
          spacing: Style.marginS

          Repeater {
            model: root.windows

            delegate: Rectangle {
              id: windowCard
              required property var modelData

              readonly property var captureToplevel: root.findToplevel(modelData)

              width: root.cardWidth
              height: root.cardHeight
              color: "transparent"
              clip: true

              Rectangle {
                id: thumbnailArea
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: cardFooter.top
                anchors.bottomMargin: Style.marginXS
                color: Color.mSurface
                radius: Style.radiusS
                clip: true

                ScreencopyView {
                  id: windowCapture
                  anchors.fill: parent
                  anchors.margins: Style.marginXS
                  captureSource: windowCard.captureToplevel
                  // Snapshot mode is the low-cost default; live capture is an
                  // explicit plugin option for users who prefer it.
                  live: root.livePreviews && root.visible
                  paintCursor: false
                  visible: hasContent
                }

                IconImage {
                  anchors.centerIn: parent
                  width: 48
                  height: 48
                  visible: !windowCapture.hasContent
                  source: ThemeIcons.iconForAppId(windowCard.modelData?.appId?.toLowerCase())
                  smooth: true
                  asynchronous: true
                  opacity: 0.8
                }
              }

              Rectangle {
                id: cardFooter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 42
                radius: Style.radiusS
                color: cardMouse.containsMouse ? Color.mHover : Color.mSurfaceVariant
                border.color: windowCard.modelData?.isFocused ? Color.mPrimary : Color.mOutline
                border.width: Style.borderS

                Behavior on color {
                  ColorAnimation { duration: Style.animationFast }
                }

                RowLayout {
                  anchors.fill: parent
                  anchors.leftMargin: Style.marginS
                  anchors.rightMargin: Style.marginS
                  spacing: Style.marginS

                  IconImage {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    source: ThemeIcons.iconForAppId(windowCard.modelData?.appId?.toLowerCase())
                    smooth: true
                    asynchronous: true
                  }

                  NText {
                    Layout.fillWidth: true
                    text: windowCard.modelData?.title || windowCard.modelData?.appId || "Unknown window"
                    pointSize: Style.fontSizeS
                    font.weight: windowCard.modelData?.isFocused ? Font.Bold : Font.Normal
                    color: cardMouse.containsMouse ? Color.mOnHover : Color.mOnSurface
                    elide: Text.ElideRight
                  }
                }
              }

              MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  CompositorService.focusWindow(windowCard.modelData);
                  root.close();
                }
              }
            }
          }
        }
      }
    }
  }
}
