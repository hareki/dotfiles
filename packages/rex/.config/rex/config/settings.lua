-- Rex.app's settings, kept in macOS preferences that no file sets, as client.setting.* actions and
-- values. Apply Settings (features/settings-import.lua) sets them, over Settings window changes
return {
  -- [[ Themes ]]
  { 'themes.dark.palette', 'Catppuccin Mocha' },
  { 'themes.light.palette', 'merino-light' },

  -- [[ Interface ]]
  { 'interface.appearance.style', 'glass' },
  { 'interface.appearance.tint', true },
  { 'interface.toolbar.layout', 'above' },
  { 'interface.toolbar.auto_hide_toolbar', 'always_show' },
  { 'interface.tab_behavior.fill', false },
  { 'interface.tabs.color', 'always' },
  { 'interface.tabs.shell_icon_theme', 'theme' },
  { 'interface.tabs.count', 5 },
  { 'interface.panes.density', 'comfortable' },
  { 'interface.panes.headers', 'always_show' },
  { 'interface.pane_padding.color', 'off' },
  { 'interface.active_panes.active_border', false },
  { 'interface.active_panes.active_border_color', 'accent' },
  { 'interface.active_panes.active_border_opacity', 50 },
  { 'interface.active_panes.active_border_animation', 'fade' },
  { 'interface.inactive_panes.content_opacity', 65 },
  { 'interface.inactive_panes.surface_opacity', 65 },
  { 'interface.splits_focus.focus_follows_mouse', false },
  { 'interface.animation.style', 'natural' },

  -- [[ Terminal ]]
  { 'terminal.typography.font', 'Maple Mono NF Rex' },
  { 'terminal.typography.style', 'Regular' },
  { 'terminal.typography.size', 18.5 },
  -- Percent of the font's own line height added
  { 'terminal.typography.line_height', 28 },
  { 'terminal.colors.contrast', false },
  -- No config in the repo asks for a cursor shape or blink, so every program shows this style
  { 'terminal.cursor.blink', 'normal' },
  { 'terminal.cursor.style', 'block' },
  { 'terminal.cursor.force', true },
  { 'terminal.cursor.shaders', true },
  { 'terminal.cursor.shader', 'blaze_tapered' },
  { 'terminal.selection.foreground', 'theme' },
  { 'terminal.selection.background', 'theme' },
  { 'terminal.selection.corners', true },
  { 'terminal.scrolling.smooth', false },
  { 'terminal.path_browser.recent_paths', false },
}
