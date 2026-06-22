// Split Workspaces — per-monitor workspace indicator for noctalia.
//
// noctalia's built-in Workspace widget labels Hyprland workspaces by their global
// id, so with the split-monitor-workspaces layout the monitors read 1-10 / 11-20 /
// 21-30 instead of each starting at 1. This widget shows only the workspaces on the
// monitor it lives on and renumbers them 1..N for display, while still focusing the
// real (global) workspace by name. It reuses noctalia's own WorkspacePill so the
// look is identical to the stock widget — no system files are patched.

import QtQuick
import Quickshell
import qs.Commons
import qs.Modules.Bar.Extras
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
  readonly property bool enableScrollWheel: setting("enableScrollWheel", true)
  readonly property bool reverseScroll: Settings.data.general.reverseScroll
  readonly property real textRatio: 0.50

  property int horizontalPadding: Style.marginS
  property int spacingBetweenPills: Style.marginXS

  // Focus "wave" effect, mirrored from the stock widget.
  property int lastFocusedWorkspaceId: -1
  property real masterProgress: 0.0
  property bool effectsActive: false
  property color effectColor: Color.mPrimary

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
    var next = (current + offset) % localWorkspaces.count;
    if (next < 0)
      next = localWorkspaces.count - 1;
    if (next === current)
      return;
    const ws = localWorkspaces.get(next);
    if (ws)
      CompositorService.switchToWorkspace(ws); // focuses by real name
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

    localWorkspaces.clear();
    var n = 0;
    for (var j = 0; j < list.length; j++) {
      const w = list[j];
      if (hideUnoccupied && !w.isOccupied && !w.isFocused)
        continue;
      n++;
      localWorkspaces.append({
        "id": w.id,
        "idx": n, // 1..N for this monitor — what WorkspacePill renders
        "name": w.name, // real global name — what switchToWorkspace uses to focus
        "output": target,
        "isFocused": w.isFocused,
        "isActive": w.isActive,
        "isUrgent": w.isUrgent,
        "isOccupied": w.isOccupied
      });
    }
    updateWorkspaceFocus();
  }

  function triggerUnifiedWave() {
    effectColor = Color.mPrimary;
    masterAnimation.restart();
  }

  function updateWorkspaceFocus() {
    for (var i = 0; i < localWorkspaces.count; i++) {
      const ws = localWorkspaces.get(i);
      if (ws.isFocused === true) {
        if (root.lastFocusedWorkspaceId !== -1 && root.lastFocusedWorkspaceId !== ws.id)
          root.triggerUnifiedWave();
        root.lastFocusedWorkspaceId = ws.id;
        break;
      }
    }
  }

  Component.onCompleted: rebuild()
  onScreenNameChanged: rebuild()

  Connections {
    target: CompositorService
    function onWorkspacesChanged() {
      root.rebuild();
    }
  }

  SequentialAnimation {
    id: masterAnimation
    PropertyAction {
      target: root
      property: "effectsActive"
      value: true
    }
    NumberAnimation {
      target: root
      property: "masterProgress"
      from: 0.0
      to: 1.0
      duration: Style.animationSlow * 2
      easing.type: Easing.OutQuint
    }
    PropertyAction {
      target: root
      property: "effectsActive"
      value: false
    }
    PropertyAction {
      target: root
      property: "masterProgress"
      value: 0.0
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
      delegate: WorkspacePill {
        required property var model
        workspace: model
        isVertical: false
        baseDimensionRatio: root.baseDimensionRatio
        capsuleHeight: root.capsuleHeight
        barHeight: root.barHeight
        labelMode: root.labelMode
        fontWeight: root.fontWeight
        characterCount: root.characterCount
        textRatio: root.textRatio
        showLabelsOnlyWhenOccupied: root.showLabelsOnlyWhenOccupied
        focusedColor: root.focusedColor
        occupiedColor: root.occupiedColor
        emptyColor: root.emptyColor
        masterProgress: root.masterProgress
        effectsActive: root.effectsActive
        effectColor: root.effectColor
        getWorkspaceWidth: root.getWorkspaceWidth
        getWorkspaceHeight: root.getWorkspaceHeight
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
      delegate: WorkspacePill {
        required property var model
        workspace: model
        isVertical: true
        baseDimensionRatio: root.baseDimensionRatio
        capsuleHeight: root.capsuleHeight
        barHeight: root.barHeight
        labelMode: root.labelMode
        fontWeight: root.fontWeight
        characterCount: root.characterCount
        textRatio: root.textRatio
        showLabelsOnlyWhenOccupied: root.showLabelsOnlyWhenOccupied
        focusedColor: root.focusedColor
        occupiedColor: root.occupiedColor
        emptyColor: root.emptyColor
        masterProgress: root.masterProgress
        effectsActive: root.effectsActive
        effectColor: root.effectColor
        getWorkspaceWidth: root.getWorkspaceWidth
        getWorkspaceHeight: root.getWorkspaceHeight
      }
    }
  }
}
