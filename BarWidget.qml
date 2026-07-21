// Split Workspaces — per-monitor workspace indicator for noctalia.
//
// noctalia's built-in Workspace widget labels Hyprland workspaces by their global
// id, so with the split-monitor-workspaces layout the monitors read 1-10 / 11-20 /
// 21-30 instead of each starting at 1. This widget shows only the workspaces on the
// monitor it lives on and renumbers them 1..N for display, while still focusing the
// real (global) workspace by name. Its lightweight pills follow noctalia's visual
// settings without loading the stock widget's full animation stack.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Services.Compositor
import qs.Widgets

Item {
  id: root

  // Standard bar-widget properties injected by noctalia's BarWidgetLoader.
  property ShellScreen screen
  property string widgetId: ""
  property string section: ""
  property int sectionWidgetIndex: -1
  property int sectionWidgetsCount: 0
  property var pluginApi: null

  readonly property string screenName: screen ? screen.name : ""
  property var nativeMonitor: null

  function resolveNativeMonitor() {
    const monitors = Hyprland.monitors?.values || [];
    for (var i = 0; i < monitors.length; i++) {
      if ((monitors[i].name || "").toLowerCase() === screenName.toLowerCase()) {
        nativeMonitor = monitors[i];
        return;
      }
    }
    nativeMonitor = null;
  }

  // Per-instance settings from the bar config, with defaults that mirror the stock
  // Workspace widget so this drops in looking the same.
  property var widgetSettings: {
    if (section && sectionWidgetIndex >= 0 && screenName) {
      var widgets = Settings.getBarWidgetsForScreen(screenName)[section];
      if (widgets && sectionWidgetIndex < widgets.length)
        return widgets[sectionWidgetIndex];
    }
    return {};
  }
  function setting(key, def) {
    return (widgetSettings[key] !== undefined) ? widgetSettings[key] : def;
  }
  function pluginSetting(key, def) {
    if (!pluginApi || !pluginApi.pluginSettings)
      return def;
    const value = pluginApi.pluginSettings[key];
    return value !== undefined ? value : def;
  }

  readonly property string barPosition: Settings.getBarPositionForScreen(screenName)
  readonly property bool isVertical: barPosition === "left" || barPosition === "right"
  readonly property real barHeight: Style.getBarHeightForScreen(screenName)
  readonly property real capsuleHeight: Style.getCapsuleHeightForScreen(screenName)

  readonly property string labelMode: setting("labelMode", "index")
  readonly property bool hasLabel: labelMode !== "none"
  readonly property int fontWeight: {
    var fw = setting("fontWeight", "bold");
    if (fw === "regular")
      return Style.fontWeightRegular;
    if (fw === "medium")
      return Style.fontWeightMedium;
    if (fw === "semibold")
      return Style.fontWeightSemiBold;
    return Style.fontWeightBold;
  }
  readonly property bool hideUnoccupied: setting("hideUnoccupied", false)
  readonly property int characterCount: {
    var c = setting("characterCount", 2);
    return isVertical ? Math.min(c, 2) : c;
  }
  readonly property real pillSize: setting("pillSize", 0.6)
  readonly property real baseDimensionRatio: pillSize
  readonly property bool showLabelsOnlyWhenOccupied: setting("showLabelsOnlyWhenOccupied", true)
  readonly property string focusedColor: setting("focusedColor", "primary")
  readonly property string occupiedColor: setting("occupiedColor", "secondary")
  readonly property string emptyColor: setting("emptyColor", "secondary")
  readonly property bool enableScrollWheel: pluginSetting("enableScrollWheel", setting("enableScrollWheel", true))
  readonly property bool reverseScroll: pluginSetting("reverseScroll", Settings.data.general.reverseScroll)
  readonly property bool wrapScroll: pluginSetting("wrapScroll", false)
  readonly property bool showWindowPreviews: pluginSetting("showWindowPreviews", setting("showWindowPreviews", true))
  readonly property bool liveWindowPreviews: pluginSetting("liveWindowPreviews", false)
  readonly property int previewDelay: pluginSetting("previewDelay", 300)
  readonly property real textRatio: 0.50

  property int horizontalPadding: Style.marginS
  property int spacingBetweenPills: Style.marginXS

  // Wheel debounce state.
  property int wheelAccumulatedDelta: 0
  property bool wheelCooldown: false

  // Display model: this monitor's workspaces, renumbered 1..N (idx), real name kept.
  property ListModel localWorkspaces: ListModel {}

  implicitWidth: isVertical ? barHeight : computeWidth()
  implicitHeight: isVertical ? computeHeight() : barHeight

  // ---- Pill sizing (copied from the stock widget; uses idx for label width) ----
  function getWorkspaceWidth(ws, activeOverride) {
    const d = Math.round(capsuleHeight * root.baseDimensionRatio);
    const isActive = activeOverride !== undefined ? activeOverride : ws.isActive;
    const factor = isActive ? 2.2 : 1;
    if (labelMode === "none")
      return Style.toOdd(d * factor);

    var idxText = ws.idx.toString();
    var displayText = idxText;
    if (ws.name && ws.name.length > 0) {
      if (labelMode === "name")
        displayText = ws.name.substring(0, characterCount);
      else if (labelMode === "index+name")
        displayText = idxText + " " + ws.name.substring(0, characterCount);
    }
    const textWidth = displayText.length * (d * 0.4);
    const padding = d * 0.6;
    return Style.toOdd(Math.max(d * factor, textWidth + padding));
  }

  function getWorkspaceHeight(ws, activeOverride) {
    const d = Math.round(capsuleHeight * root.baseDimensionRatio);
    const isActive = activeOverride !== undefined ? activeOverride : ws.isActive;
    const factor = isActive ? 2.2 : 1;
    return Style.toOdd(d * factor);
  }

  function workspaceLabel(ws) {
    const idxText = ws.idx.toString();
    if (!ws.name || ws.name.length === 0 || labelMode === "index")
      return idxText;
    if (labelMode === "name")
      return ws.name.substring(0, characterCount);
    if (labelMode === "index+name")
      return idxText + (isVertical ? "" : " ")
             + ws.name.substring(0, isVertical ? 1 : characterCount);
    return "";
  }

  function pillColor(ws, hovered) {
    if (hovered)
      return Color.mHover;
    if (ws.isFocused)
      return Color.resolveColorKey(focusedColor);
    if (ws.isUrgent)
      return Color.mError;
    if (ws.isOccupied)
      return Color.resolveColorKey(occupiedColor);
    return Qt.alpha(Color.resolveColorKey(emptyColor), 0.3);
  }

  function pillTextColor(ws, hovered) {
    if (hovered)
      return Color.mOnHover;
    if (ws.isFocused)
      return Color.resolveOnColorKey(focusedColor);
    if (ws.isUrgent)
      return Color.mOnError;
    if (ws.isOccupied)
      return Color.resolveOnColorKey(occupiedColor);
    return Color.resolveOnColorKey(emptyColor);
  }

  function computeWidth() {
    let total = 0;
    for (var i = 0; i < localWorkspaces.count; i++)
      total += getWorkspaceWidth(localWorkspaces.get(i));
    total += Math.max(localWorkspaces.count - 1, 0) * spacingBetweenPills;
    total += horizontalPadding * 2;
    return Style.toOdd(total);
  }

  function computeHeight() {
    let total = 0;
    for (var i = 0; i < localWorkspaces.count; i++)
      total += getWorkspaceHeight(localWorkspaces.get(i));
    total += Math.max(localWorkspaces.count - 1, 0) * spacingBetweenPills;
    total += horizontalPadding * 2;
    return Style.toOdd(total);
  }

  function getFocusedLocalIndex() {
    for (var i = 0; i < localWorkspaces.count; i++) {
      if (localWorkspaces.get(i).isFocused === true)
        return i;
    }
    return -1;
  }

  // Cycle within this monitor's workspaces only.
  function switchByOffset(offset) {
    if (localWorkspaces.count <= 1)
      return;
    var current = getFocusedLocalIndex();
    if (current < 0)
      current = 0;
    var next = current + offset;
    if (wrapScroll) {
      next %= localWorkspaces.count;
      if (next < 0)
        next = localWorkspaces.count - 1;
    } else if (next < 0 || next >= localWorkspaces.count) {
      return;
    }
    if (next === current)
      return;
    const ws = localWorkspaces.get(next);
    if (ws)
      CompositorService.switchToWorkspace(ws); // focuses by real name
  }

  function showPreview(item, workspace) {
    previewUnload.stop();
    previewLoader.pendingAnchor = item;
    previewLoader.pendingWorkspace = workspace;
    if (!previewLoader.active)
      previewLoader.active = true;
    if (previewLoader.item)
      previewLoader.item.livePreviews = root.liveWindowPreviews;
    if (previewLoader.item)
      previewLoader.item.showDelay = root.previewDelay;
    if (previewLoader.item)
      previewLoader.item.showFor(item, root.screen, workspace,
                                 CompositorService.getWindowsForWorkspace(workspace.id));
  }

  function leavePreview(item) {
    if (previewLoader.item)
      previewLoader.item.leaveAnchor(item);
    previewUnload.restart();
  }

  // ---- Build the per-monitor model ----
  function rebuild() {
    if (!screenName)
      return;
    const target = screenName.toLowerCase();
    var list = [];
    const all = CompositorService.workspaces;
    for (var i = 0; i < all.count; i++) {
      const ws = all.get(i);
      if (ws.output && ws.output.toLowerCase() === target)
        list.push({
          "id": ws.id,
          "name": ws.name,
          "isFocused": ws.isFocused,
          "isActive": ws.isActive,
          "isUrgent": ws.isUrgent,
          "isOccupied": ws.isOccupied
        });
    }
    // Stable per-monitor numbering: order by the real global id.
    list.sort(function (a, b) {
      return a.id - b.id;
    });

    var targetList = [];
    var n = 0;
    for (var k = 0; k < list.length; k++) {
      const w = list[k];
      if (hideUnoccupied && !w.isOccupied && !w.isFocused)
        continue;
      n++;
      targetList.push({
        "id": w.id,
        "idx": n, // 1..N for this monitor — what the pill renders
        "name": w.name, // real global name — what switchToWorkspace uses to focus
        "output": target,
        "isFocused": w.isFocused,
        "isActive": w.isActive,
        "isUrgent": w.isUrgent,
        "isOccupied": w.isOccupied
      });
    }

    // Preserve delegates instead of clearing the model on every compositor
    // refresh. This avoids repeated popup/delegate incubation and
    // keeps CPU use low when window titles update frequently.
    var index = 0;
    while (index < localWorkspaces.count || index < targetList.length) {
      if (index < localWorkspaces.count && index < targetList.length) {
        const current = localWorkspaces.get(index);
        const next = targetList[index];
        if (current.id === next.id) {
          // CompositorService recreates its model for many Hyprland events.
          // Avoid notifying every pill when the workspace data is unchanged.
          if (current.idx !== next.idx || current.name !== next.name ||
              current.output !== next.output ||
              current.isFocused !== next.isFocused ||
              current.isActive !== next.isActive ||
              current.isUrgent !== next.isUrgent ||
              current.isOccupied !== next.isOccupied)
            localWorkspaces.set(index, next);
          index++;
        } else {
          localWorkspaces.remove(index);
        }
      } else if (index < localWorkspaces.count) {
        localWorkspaces.remove(index);
      } else {
        localWorkspaces.append(targetList[index]);
        index++;
      }
    }
  }

  Component.onCompleted: {
    resolveNativeMonitor();
    Qt.callLater(root.rebuild);
  }
  onScreenNameChanged: {
    resolveNativeMonitor();
    Qt.callLater(root.rebuild);
  }

  // Monitor-local signals change only when this screen's active workspace or
  // focus really changes; unlike the aggregate workspace model, they are not
  // republished for window-title events.
  Connections {
    target: root.nativeMonitor
    function onActiveWorkspaceChanged() {
      Qt.callLater(root.rebuild);
    }
    function onFocusedChanged() {
      Qt.callLater(root.rebuild);
    }
  }

  // Reconcile occupancy, urgency and rare structural changes periodically.
  Timer {
    interval: 2000
    repeat: true
    running: root.visible
    onTriggered: root.rebuild()
  }

  // Window metadata is only needed while a preview exists.
  Connections {
    target: CompositorService
    enabled: previewLoader.active
    function onWindowListChanged() {
      if (previewLoader.item)
        previewLoader.item.refresh();
    }
  }

  // PopupWindows are comparatively expensive even while hidden. Instantiate
  // the preview only for an actual hover and release it again after closing.
  Loader {
    id: previewLoader
    active: false
    source: "WorkspacePreview.qml"
    property var pendingAnchor: null
    property var pendingWorkspace: null
    onLoaded: {
      if (item && pendingAnchor && pendingWorkspace) {
        item.livePreviews = root.liveWindowPreviews;
        item.showDelay = root.previewDelay;
        item.showFor(pendingAnchor, root.screen, pendingWorkspace,
                     CompositorService.getWindowsForWorkspace(pendingWorkspace.id));
      }
    }
  }

  Connections {
    target: previewLoader.item
    function onVisibleChanged() {
      if (previewLoader.item && !previewLoader.item.visible &&
          !previewLoader.item.anchorHovered)
        previewUnload.restart();
    }
  }

  Timer {
    id: previewUnload
    interval: 800
    repeat: false
    onTriggered: {
      if (previewLoader.item && !previewLoader.item.visible &&
          !previewLoader.item.anchorHovered && !previewLoader.item.popupHovered) {
        previewLoader.active = false;
        previewLoader.pendingAnchor = null;
        previewLoader.pendingWorkspace = null;
      }
    }
  }

  Timer {
    id: wheelDebounce
    interval: 150
    repeat: false
    onTriggered: {
      root.wheelCooldown = false;
      root.wheelAccumulatedDelta = 0;
    }
  }

  // Scroll over the widget to switch workspaces on this monitor.
  WheelHandler {
    target: root
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    enabled: root.enableScrollWheel
    onWheel: function (event) {
      if (root.wheelCooldown)
        return;
      var dy = event.angleDelta.y;
      var dx = event.angleDelta.x;
      var delta = (Math.abs(dy) >= Math.abs(dx)) ? dy : dx;
      root.wheelAccumulatedDelta += delta;
      const step = 120;
      if (Math.abs(root.wheelAccumulatedDelta) >= step) {
        var direction = root.wheelAccumulatedDelta > 0 ? -1 : 1;
        if (root.reverseScroll)
          direction *= -1;
        root.switchByOffset(direction);
        root.wheelCooldown = true;
        wheelDebounce.restart();
        root.wheelAccumulatedDelta = 0;
        event.accepted = true;
      }
    }
  }

  // Horizontal layout (top/bottom bars).
  Row {
    id: pillRow
    spacing: spacingBetweenPills
    x: horizontalPadding
    y: 0
    visible: !isVertical

    Repeater {
      model: localWorkspaces
      delegate: Item {
        id: horizontalPill
        required property var model
        width: root.getWorkspaceWidth(model)
        height: root.barHeight

        Rectangle {
          anchors.centerIn: parent
          width: parent.width
          height: Style.toOdd(root.capsuleHeight * root.baseDimensionRatio)
          radius: Style.radiusM
          color: root.pillColor(horizontalPill.model, horizontalMouse.containsMouse)

          Behavior on color {
            enabled: !Color.isTransitioning
            ColorAnimation { duration: Style.animationFast }
          }

          NText {
            anchors.fill: parent
            visible: root.hasLabel && (!root.showLabelsOnlyWhenOccupied ||
                     horizontalPill.model.isOccupied || horizontalPill.model.isFocused)
            text: root.workspaceLabel(horizontalPill.model)
            family: Settings.data.ui.fontFixed
            pointSize: parent.height * root.textRatio
            applyUiScale: false
            font.capitalization: Font.AllUppercase
            font.weight: root.fontWeight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.pillTextColor(horizontalPill.model, horizontalMouse.containsMouse)
          }
        }

        MouseArea {
          id: horizontalMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onEntered: {
            if (root.showWindowPreviews)
              root.showPreview(horizontalPill, horizontalPill.model);
          }
          onExited: root.leavePreview(horizontalPill)
          onClicked: CompositorService.switchToWorkspace(horizontalPill.model)
        }
      }
    }
  }

  // Vertical layout (left/right bars).
  Column {
    id: pillColumn
    spacing: spacingBetweenPills
    x: 0
    y: horizontalPadding
    visible: isVertical

    Repeater {
      model: localWorkspaces
      delegate: Item {
        id: verticalPill
        required property var model
        width: root.barHeight
        height: root.getWorkspaceHeight(model)

        Rectangle {
          anchors.centerIn: parent
          width: Style.toOdd(root.capsuleHeight * root.baseDimensionRatio)
          height: parent.height
          radius: Style.radiusM
          color: root.pillColor(verticalPill.model, verticalMouse.containsMouse)

          Behavior on color {
            enabled: !Color.isTransitioning
            ColorAnimation { duration: Style.animationFast }
          }

          NText {
            anchors.fill: parent
            visible: root.hasLabel && (!root.showLabelsOnlyWhenOccupied ||
                     verticalPill.model.isOccupied || verticalPill.model.isFocused)
            text: root.workspaceLabel(verticalPill.model)
            family: Settings.data.ui.fontFixed
            pointSize: parent.width * root.textRatio
            applyUiScale: false
            font.capitalization: Font.AllUppercase
            font.weight: root.fontWeight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            color: root.pillTextColor(verticalPill.model, verticalMouse.containsMouse)
          }
        }

        MouseArea {
          id: verticalMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onEntered: {
            if (root.showWindowPreviews)
              root.showPreview(verticalPill, verticalPill.model);
          }
          onExited: root.leavePreview(verticalPill)
          onClicked: CompositorService.switchToWorkspace(verticalPill.model)
        }
      }
    }
  }
}
