{ pkgs, lib, rscode, ... }:
let
  inherit (import ../config/theme.nix) palette font ansi;
  upstream = rscode.packages.${pkgs.stdenv.hostPlatform.system}.default;
  # 1.151.0.5's part_grid.rs::middle_section always reserves 35px for
  # the custom title bar. The upstream flake ships a prebuilt executable.
  # Only adjust its three height loads, never the shared float constants.
  nativeLayout =
    if upstream.version == "1.151.0.5" && pkgs.stdenv.hostPlatform.system == "x86_64-linux" then
      upstream.overrideAttrs (old: {
        postPatch = old.postPatch + ''
          ${pkgs.python3}/bin/python3 - <<'PY'
          import struct
          from pathlib import Path

          exe = Path("rscode")
          data = bytearray(exe.read_bytes())
          # RIP-relative movss loads. The text segment is 0x1000 above its file offset.
          for offset, height in [(0x31db268, 61), (0x31db284, 61), (0x31db28e, 35)]:
              rip = offset + 0x1000 + 8
              source = rip + struct.unpack_from("<i", data, offset + 4)[0]
              if data[offset:offset+4] != bytes.fromhex("f3 0f 10 0d") or data[source:source+4] != struct.pack("<f", height):
                  raise ValueError("Unexpected RSCode middle_section layout")
              # Keep the 26px banner when present, otherwise reserve nothing.
              target = data.index(struct.pack("<f", height - 35), 0x280000, 0x290000)
              struct.pack_into("<i", data, offset + 4, target - rip)
          exe.write_bytes(data)
          PY
        '';
      })
    else upstream;
  # GPUI's X11 scale covers menus, sidebar, editor and terminal together.
  uiPixels = 13;
  # XWayland uses physical pixels here. Include the focused output scale at launch.
  targetPixels = font.pixels;
  scale = toString (targetPixels * 1.0 / uiPixels);
  scaled = pkgs.symlinkJoin {
    name = "rscode-${upstream.version}";
    paths = [ nativeLayout ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/rscode" --run '
        if [[ -n $DISPLAY ]]; then
          export BORING_RSCODE_WAYLAND="$WAYLAND_DISPLAY"
          unset WAYLAND_DISPLAY
          scale=$(niri msg -j focused-output 2>/dev/null |
            ${pkgs.jq}/bin/jq -er "(.logical.scale // 1) * ${scale}") || scale=${scale}
          export GPUI_X11_SCALE_FACTOR="$scale"
        fi
      '
    '';
  };
  terminalColors = lib.listToAttrs (lib.imap0 (i: name:
    lib.nameValuePair "terminal.ansi${name}" (builtins.elemAt ansi i)
  ) [
    "Black" "Red" "Green" "Yellow" "Blue" "Magenta" "Cyan" "White"
    "BrightBlack" "BrightRed" "BrightGreen" "BrightYellow" "BrightBlue" "BrightMagenta" "BrightCyan" "BrightWhite"
  ]);
  # Keep the built-in open commands. Override only when that pane is visible.
  keybindings = pkgs.writeText "rscode-keybindings.json" (builtins.toJSON [
    {
      key = "ctrl+shift+e";
      command = "workbench.action.toggleSidebarVisibility";
      when = "sideBarVisible && foldersViewVisible && !inQuickOpen && !layoutMode";
    }
    {
      key = "ctrl+shift+x";
      command = "workbench.action.toggleSidebarVisibility";
      when = "sideBarVisible && activeViewlet == 'workbench.view.extensions' && !inQuickOpen && !layoutMode";
    }
  ]);
  settings = pkgs.writeText "rscode-settings.json" (builtins.toJSON {
    # Let Niri omit the otherwise empty title bar and application icon.
    "window.titleBarStyle" = "native";
    "window.customTitleBarVisibility" = "never";
    "window.menuBarVisibility" = "toggle";
    "window.commandCenter" = false;
    "workbench.layoutControl.enabled" = false;
    "workbench.activityBar.location" = "hidden";
    "workbench.editor.showTabs" = "multiple";
    "workbench.statusBar.visible" = true;
    "workbench.startupEditor" = "none";
    "editor.minimap.enabled" = false;
    "editor.stickyScroll.enabled" = false;
    "editor.codeLens" = false;
    "breadcrumbs.enabled" = false;

    # Let Niri keep control of the window while focusing on the editor.
    "zenMode.fullScreen" = false;
    "zenMode.centerLayout" = false;
    "zenMode.hideActivityBar" = true;
    "zenMode.hideStatusBar" = true;
    "zenMode.hideLineNumbers" = false;
    "zenMode.showTabs" = "none";

    "editor.fontFamily" = font.family;
    "editor.fontSize" = uiPixels;
    "terminal.integrated.fontFamily" = font.family;
    "terminal.integrated.fontSize" = uiPixels;
    "workbench.colorTheme" = "Dark Modern";
    "workbench.colorCustomizations" = with palette; terminalColors // {
      "editor.background" = base00;
      "editor.foreground" = base05;
      "editor.selectionBackground" = selection;
      "editorCursor.foreground" = base0A;
      "sideBar.background" = base01;
      "activityBar.background" = base01;
      "statusBar.background" = base01;
      "terminal.background" = base00;
      "terminal.foreground" = base05;
      "focusBorder" = base0D;
    };
  });
in
{
  home.packages = [ scaled ];

  # Keep settings writable for edits made in RSCode.
  home.activation.rscode = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "$HOME/.rscode/User/settings.json" ]; then
      run install -Dm600 ${settings} "$HOME/.rscode/User/settings.json"
    fi
    if [ ! -e "$HOME/.rscode/User/keybindings.json" ]; then
      run install -Dm600 ${keybindings} "$HOME/.rscode/User/keybindings.json"
    fi
  '';
}
