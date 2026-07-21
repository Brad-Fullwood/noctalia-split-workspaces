import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Widgets

ColumnLayout {
  id: root

  property var pluginApi: null
  property bool loaded: false
  property bool enableScrollWheel: true
  property bool reverseScroll: false
  property bool wrapScroll: false
  property bool showWindowPreviews: true
  property bool liveWindowPreviews: false
  property int previewDelay: 300

  spacing: Style.marginL

  function loadSettings() {
    if (!pluginApi || !pluginApi.pluginSettings)
      return;
    loaded = false;
    const settings = pluginApi.pluginSettings;
    enableScrollWheel = settings.enableScrollWheel ?? true;
    reverseScroll = settings.reverseScroll ?? false;
    wrapScroll = settings.wrapScroll ?? false;
    showWindowPreviews = settings.showWindowPreviews ?? true;
    liveWindowPreviews = settings.liveWindowPreviews ?? false;
    previewDelay = settings.previewDelay ?? 300;
    loaded = true;
  }

  function saveSettings() {
    if (!loaded || !pluginApi)
      return;
    const settings = pluginApi.pluginSettings;
    settings.enableScrollWheel = enableScrollWheel;
    settings.reverseScroll = reverseScroll;
    settings.wrapScroll = wrapScroll;
    settings.showWindowPreviews = showWindowPreviews;
    settings.liveWindowPreviews = liveWindowPreviews;
    settings.previewDelay = previewDelay;
    pluginApi.saveSettings();
  }

  Component.onCompleted: loadSettings()
  onPluginApiChanged: loadSettings()

  NLabel {
    Layout.fillWidth: true
    label: "Workspace previews"
    description: "Preview the windows on a workspace without switching to it."
  }

  NToggle {
    label: "Show previews on hover"
    description: "Hover a workspace number to open its window preview."
    checked: root.showWindowPreviews
    onToggled: value => {
      root.showWindowPreviews = value;
      root.saveSettings();
    }
  }

  NToggle {
    enabled: root.showWindowPreviews
    label: "Use live previews"
    description: "Continuously update thumbnails while the preview is open. Snapshot mode uses less power."
    checked: root.liveWindowPreviews
    onToggled: value => {
      root.liveWindowPreviews = value;
      root.saveSettings();
    }
  }

  NSpinBox {
    enabled: root.showWindowPreviews
    label: "Hover delay"
    description: "How long to hover before the preview opens."
    from: 0
    to: 1000
    stepSize: 50
    suffix: " ms"
    value: root.previewDelay
    onValueChanged: {
      if (root.loaded && root.previewDelay !== value) {
        root.previewDelay = value;
        root.saveSettings();
      }
    }
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginM
    Layout.bottomMargin: Style.marginM
  }

  NLabel {
    Layout.fillWidth: true
    label: "Workspace scrolling"
    description: "Configure the mouse wheel over the workspace numbers."
  }

  NToggle {
    label: "Enable mouse-wheel switching"
    description: "Scroll over the widget to change workspace on that monitor."
    checked: root.enableScrollWheel
    onToggled: value => {
      root.enableScrollWheel = value;
      root.saveSettings();
    }
  }

  NToggle {
    enabled: root.enableScrollWheel
    label: "Reverse scroll direction"
    description: "Swap the next and previous workspace directions."
    checked: root.reverseScroll
    onToggled: value => {
      root.reverseScroll = value;
      root.saveSettings();
    }
  }

  NToggle {
    enabled: root.enableScrollWheel
    label: "Wrap at the ends"
    description: "Continue from the last workspace to the first, and vice versa."
    checked: root.wrapScroll
    onToggled: value => {
      root.wrapScroll = value;
      root.saveSettings();
    }
  }

  NDivider {
    Layout.fillWidth: true
    Layout.topMargin: Style.marginM
    Layout.bottomMargin: Style.marginM
  }

  NText {
    Layout.fillWidth: true
    text: "Hyprland's vertical workspace animation and optional horizontal scrolling window layout are configured through the bundled HyprlandIntegration.lua module. See the README for the one-line integration."
    pointSize: Style.fontSizeS
    color: Color.mOnSurfaceVariant
    wrapMode: Text.WordWrap
  }
}
