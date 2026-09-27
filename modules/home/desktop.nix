{ pkgs, config, ... }:
let
  c = import ./colors.nix;
  font = "JetBrainsMono Nerd Font";

  # Out-of-store link so edits to the repo copy apply without a rebuild.
  dotfile = path: config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/.config/nixos/dotfiles/${path}";

  powermenu = pkgs.writeShellScriptBin "powermenu" ''
    case $(printf 'lock\nlogout\nreboot\nshutdown' | fuzzel --dmenu --prompt 'power> ') in
      lock)     hyprlock ;;
      logout)   uwsm stop ;;
      reboot)   systemctl reboot ;;
      shutdown) systemctl poweroff ;;
    esac
  '';

  # Toggle one eww popover on the focused monitor, closing anything else open.
  # With no argument it just closes everything. While a popover is open, a
  # transparent `closer` window covers each monitor (below the bar) so that
  # clicking anywhere outside the popover dismisses it.
  eww-toggle = pkgs.writeShellScriptBin "eww-toggle" ''
    win=$1
    open=$(eww active-windows | cut -d: -f1)
    [ -n "$open" ] && eww close $open
    state=''${XDG_RUNTIME_DIR:-/tmp}/eww-popover
    if [ -n "$win" ] && grep -qx "$win" <<<"$open"; then win=; fi
    # waybar-popover-module reads this to highlight the matching bar module.
    echo "$win" > "$state"
    pkill -RTMIN+8 -f '/bin/waybar$'
    if [ -n "$win" ]; then
      for m in $(hyprctl monitors -j | jq -r '.[].name'); do
        eww open closer --id "closer-$m" --screen "$m"
      done
      screen=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')
      eww open "$win" --screen "$screen"
      if [ "$win" = control-center ]; then
        eww update bright="$(~/.config/eww/scripts/brightness.sh get)" &
      fi
    fi
  '';

  # Bar modules whose popover can be open, highlighted like the active
  # workspace while it is. Built-in waybar modules can't take a class from
  # outside, so these replace pulseaudio and clock.
  #   volume: streams on every sink change or popover change
  #   clock / control-center: one-shot, re-run on signal 8 (sent by eww-toggle)
  waybar-popover-module = pkgs.writeShellScriptBin "waybar-popover-module" ''
    state=''${XDG_RUNTIME_DIR:-/tmp}/eww-popover
    touch "$state"
    active() { [ "$(cat "$state")" = "$1" ] && echo active; }
    emit() { jq -nc --arg text "$1" --arg class "$2" '{ text: $text, class: ($class | split(" ") | map(select(. != ""))) }'; }

    volume() {
      local vol muted icon
      vol=$(pactl get-sink-volume @DEFAULT_SINK@ | grep -o '[0-9]*%' | head -1 | tr -d %)
      if pactl get-sink-mute @DEFAULT_SINK@ | grep -q yes; then
        emit "󰝟 muted" "muted $(active volume-popup)"
        return
      fi
      if   [ "''${vol:-0}" -lt 34 ]; then icon=󰕿
      elif [ "$vol" -lt 67 ];        then icon=󰖀
      else                                icon=󰕾
      fi
      emit "$icon $vol%" "$(active volume-popup)"
    }

    case $1 in
      volume)
        volume
        { pactl subscribe | grep --line-buffered "'change' on sink" &
          ${pkgs.inotify-tools}/bin/inotifywait -m -q -e close_write "$state"; } |
          while read -r _; do volume; done
        ;;
      clock)          emit "$(date '+%a %m-%d  %H:%M')" "$(active calendar-popup)" ;;
      control-center) emit "󰒓" "$(active control-center)" ;;
    esac
  '';

  # Current-location weather for waybar (wttr.in geolocates by IP; `u` = °F).
  waybar-weather = pkgs.writeShellScriptBin "waybar-weather" ''
    PATH=${pkgs.lib.makeBinPath [ pkgs.curl pkgs.jq pkgs.coreutils ]}
    data=$(curl -sf --max-time 10 'https://wttr.in/?format=j1&u') || { echo '{"text":""}'; exit 0; }

    sunrise=$(jq -r '.weather[0].astronomy[0].sunrise' <<<"$data")
    sunset=$(jq -r '.weather[0].astronomy[0].sunset' <<<"$data")
    now=$(date +%H%M) day=false
    [ "$now" -ge "$(date -d "$sunrise" +%H%M)" ] && [ "$now" -lt "$(date -d "$sunset" +%H%M)" ] && day=true

    jq -c --argjson day "$day" '
      .current_condition[0] as $c | .nearest_area[0].areaName[0].value as $area |
      ($c.weatherCode | tonumber) as $code |
      (if   $code == 113 then (if $day then "󰖙" else "󰖔" end)
       elif $code == 116 then "󰖕"
       elif ($code | IN(143, 248, 260)) then "󰖑"
       elif ($code | IN(200, 386, 389, 392, 395)) then "󰖓"
       elif ($code | IN(176, 263, 266, 293, 296, 299, 302, 305, 308, 311, 314, 353, 356, 359)) then "󰖗"
       elif ($code | IN(179, 182, 185, 227, 230, 281, 284, 317, 320, 323, 326, 329, 332, 335,
                        338, 350, 362, 365, 368, 371, 374, 377)) then "󰖘"
       else "󰖐" end) as $icon |
      {
        text: "\($icon) \($c.temp_F)°F",
        tooltip: "\($area) · \($c.weatherDesc[0].value) · feels \($c.FeelsLikeF)°F · humidity \($c.humidity)%"
      }' <<<"$data"
  '';

  # Steam writes a .desktop entry per installed game; hide them from the
  # launcher so only real applications (including Steam itself) are listed.
  hide-steam-games = pkgs.writeShellScript "hide-steam-games" ''
    for f in ${config.xdg.dataHome}/applications/*.desktop; do
      [ -f "$f" ] && [ ! -L "$f" ] || continue
      ${pkgs.gnugrep}/bin/grep -q 'steam://rungameid' "$f" || continue
      ${pkgs.gnugrep}/bin/grep -q '^NoDisplay=true' "$f" && continue
      echo 'NoDisplay=true' >> "$f"
    done
  '';
in {
  # ── Hyprland (Lua config lives in dotfiles/hypr) ─────────────────────────────

  xdg.configFile."hypr/hyprland.conf".text = "source = ~/.config/hypr/hyprland.lua\n";
  xdg.configFile."hypr/hyprland.lua".source = dotfile "hypr/hyprland.lua";
  xdg.configFile."hypr/colors.lua".text = ''
    return {
      active   = "rgb(${c.amber})",
      inactive = "rgb(${c.outline})",
    }
  '';
  xdg.configFile."hypr/wallpapers/A_Herefordshire_Lane.png".source =
    ../../assets/wallpapers/A_Herefordshire_Lane.png;

  # ── Neovim (config lives in dotfiles/nvim; vim.pack writes its lockfile) ─────

  xdg.configFile."nvim".source = dotfile "nvim";

  # ── Popovers (eww config lives in dotfiles/eww; palette generated here) ─────

  xdg.configFile."eww/eww.yuck".source = dotfile "eww/eww.yuck";
  xdg.configFile."eww/eww.scss".source = dotfile "eww/eww.scss";
  xdg.configFile."eww/scripts".source  = dotfile "eww/scripts";
  xdg.configFile."eww/colors.scss".text = ''
    $font: "${font}";
    ${pkgs.lib.concatStrings (pkgs.lib.mapAttrsToList (name: hex: "\$${name}: #${hex};\n")
      (removeAttrs c [ "ansi" ]))}
  '';

  systemd.user.services.eww = {
    Unit = {
      Description = "eww widget daemon";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.eww}/bin/eww daemon --no-daemonize";
      # Widget scripts and click actions need the user and system profiles.
      Environment = "PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # ── Launcher cleanup: re-run whenever Steam adds game shortcuts ──────────────

  systemd.user.paths.hide-steam-games = {
    Unit.Description = "Watch for Steam game desktop entries";
    Path.PathChanged = "${config.xdg.dataHome}/applications";
    Install.WantedBy = [ "default.target" ];
  };
  systemd.user.services.hide-steam-games = {
    Unit.Description = "Hide Steam game desktop entries from the launcher";
    Service = {
      Type = "oneshot";
      ExecStart = "${hide-steam-games}";
    };
    Install.WantedBy = [ "default.target" ];
  };

  # ── Bar ──────────────────────────────────────────────────────────────────────

  programs.waybar = {
    enable = true;
    systemd.enable = true;
    settings.main = {
      layer = "top";
      position = "top";
      height = 30;
      spacing = 0;
      modules-left   = [ "hyprland/workspaces" "hyprland/window" ];
      modules-right  = [
        "group/tray-drawer" "cpu" "memory" "battery" "custom/volume"
        "custom/weather" "custom/clock" "custom/control-center"
      ];

      "hyprland/workspaces" = {
        format = "{name}";
        sort-by = "number";
      };
      "hyprland/window" = {
        format = ": {title}";
        max-length = 80;
        separate-outputs = true;
      };
      # Tray icons stay hidden behind the chevron until it is clicked.
      "group/tray-drawer" = {
        orientation = "horizontal";
        drawer = {
          click-to-reveal = true;
          transition-left-to-right = false;
          transition-duration = 200;
        };
        modules = [ "custom/tray-toggle" "tray" ];
      };
      "custom/tray-toggle" = {
        format = "󰅁";
        tooltip = false;
      };
      tray.spacing = 6;
      cpu = {
        format = " {usage}%";
        interval = 5;
      };
      memory = {
        format = " {percentage}%";
        interval = 5;
      };
      # Hidden automatically on machines without a battery.
      battery = {
        format = "{icon} {capacity}%";
        format-charging = "󰂄 {capacity}%";
        format-icons = [ "󰁺" "󰁼" "󰁾" "󰂀" "󰁹" ];
        states = { warning = 25; critical = 10; };
      };
      "custom/volume" = {
        exec = "waybar-popover-module volume";
        return-type = "json";
        tooltip = false;
        on-click = "eww-toggle volume-popup";
        on-click-right = "pavucontrol";
        on-scroll-up = "pactl set-sink-volume @DEFAULT_SINK@ +5%";
        on-scroll-down = "pactl set-sink-volume @DEFAULT_SINK@ -5%";
      };
      "custom/weather" = {
        exec = "waybar-weather";
        return-type = "json";
        interval = 900;
      };
      "custom/clock" = {
        exec = "waybar-popover-module clock";
        return-type = "json";
        interval = 5;
        signal = 8;
        tooltip = false;
        on-click = "eww-toggle calendar-popup";
      };
      "custom/control-center" = {
        exec = "waybar-popover-module control-center";
        return-type = "json";
        interval = "once";
        signal = 8;
        tooltip = false;
        on-click = "eww-toggle control-center";
      };
    };
    style = ''
      * {
        font-family: "${font}";
        font-weight: bold;
        font-size: 18px;
        border: none;
        border-radius: 0;
        min-height: 0;
      }
      window#waybar {
        background: #${c.bg};
        color: #${c.fgDim};
        border-bottom: 1px solid #${c.outline};
      }
      #workspaces button {
        padding: 0 5px;
        color: #${c.fgDim};
        background: transparent;
      }
      #workspaces button.active {
        color: #${c.amber};
        background: #${c.bgAlt};
      }
      #workspaces button.urgent { color: #${c.error}; }
      #window { padding: 0 6px; color: #${c.fgDim}; }
      #custom-tray-toggle, #cpu, #memory, #battery, #custom-volume,
      #custom-weather, #custom-clock, #custom-control-center {
        padding: 0 8px;
        color: #${c.fgDim};
        border-left: 1px solid #${c.outline};
      }
      #tray { padding: 0 8px 0 0; }
      /* Open popover (and a revealed tray drawer, which waybar marks as
         prelight) get the active-workspace highlight. */
      #custom-volume.active, #custom-clock.active, #custom-control-center.active,
      #tray-drawer:hover #custom-tray-toggle {
        color: #${c.amber};
        background: #${c.bgAlt};
      }
      #battery.warning { color: #${c.amber}; }
      #battery.critical:not(.charging) { color: #${c.error}; }
      #custom-volume.muted { color: #${c.outline}; }
    '';
  };

  # ── Launcher ─────────────────────────────────────────────────────────────────

  programs.fuzzel = {
    enable = true;
    settings = {
      main = {
        font = "${font}:weight=bold:size=18";
        terminal = "ghostty -e";
        prompt = "\"> \"";
        icons-enabled = false;
        lines = 12;
        width = 50;
        horizontal-pad = 12;
        vertical-pad = 8;
      };
      border = {
        width = 1;
        radius = 0;
      };
      colors = {
        background     = "${c.bg}ff";
        text           = "${c.fg}ff";
        prompt         = "${c.amber}ff";
        input          = "${c.fg}ff";
        match          = "${c.amber}ff";
        selection      = "${c.bgAlt}ff";
        selection-text = "${c.amber}ff";
        selection-match = "${c.amber}ff";
        border         = "${c.amber}ff";
      };
    };
  };

  # ── Notifications ────────────────────────────────────────────────────────────

  services.mako = {
    enable = true;
    settings = {
      font = "${font} Bold 14";
      background-color = "#${c.bg}";
      text-color = "#${c.fg}";
      border-color = "#${c.amber}";
      border-size = 1;
      border-radius = 0;
      padding = "8,8,8,6";
      width = 420;
      height = 200;
      default-timeout = 5000;
      max-history = 50; # read by the eww calendar popover
      # mako has no inner borders, so the accent line is a glyph on the title,
      # echoing the notification cards in the eww calendar popover.
      format = "<span color='#${c.amber}'>▎</span><b>%s</b>\\n<span color='#${c.fgDim}'>%b</span>";
      # No buttons in mako: left-click closes, middle-click opens the app.
      on-button-left = "dismiss";
      on-button-middle = "invoke-default-action";
      "urgency=critical" = {
        border-color = "#${c.error}";
        format = "<span color='#${c.error}'>▎</span><b>%s</b>\\n<span color='#${c.fgDim}'>%b</span>";
        default-timeout = 0;
      };
      # Toggled from the calendar popover (`makoctl mode -t do-not-disturb`).
      "mode=do-not-disturb".invisible = 1;
    };
  };

  # ── Lock screen ──────────────────────────────────────────────────────────────

  programs.hyprlock = {
    enable = true;
    settings = {
      general.hide_cursor = true;
      background = [{ color = "rgb(${c.bg})"; }];
      label = [{
        text = "$TIME";
        font_family = "${font} Bold";
        font_size = 48;
        color = "rgb(${c.tan})";
        position = "0, 80";
        halign = "center";
        valign = "center";
      }];
      input-field = [{
        size = "300, 40";
        rounding = 0;
        outline_thickness = 1;
        outer_color = "rgb(${c.amber})";
        inner_color = "rgb(${c.bgAlt})";
        font_color = "rgb(${c.fg})";
        check_color = "rgb(${c.sage})";
        fail_color = "rgb(${c.error})";
        placeholder_text = "password";
        fade_on_empty = false;
        position = "0, -20";
        halign = "center";
        valign = "center";
      }];
    };
  };

  # ── Ghostty ──────────────────────────────────────────────────────────────────

  programs.ghostty = {
    enable = true;
    settings = {
      font-size      = 14;
      font-family    = "JetBrainsMonoNL Nerd Font Mono";
      maximize       = true;
      theme          = "brown";
    };
  };

  xdg.configFile."ghostty/themes/brown".text = ''
    background = #${c.bg}
    foreground = #${c.fg}

    selection-background = #${c.bgAlt}
    selection-foreground = #${c.fg}

    cursor-color = #${c.amber}
    cursor-text = #${c.bg}

    ${builtins.concatStringsSep "\n" (pkgs.lib.imap0 (i: v: "palette = ${toString i}=#${v}") c.ansi)}

    window-padding-x = 6
    window-padding-y = 4
    window-theme = dark
  '';

  # ── Automount daemon ─────────────────────────────────────────────────────────

  services.udiskie = {
    enable    = true;
    automount = true;
    tray      = "auto";
  };

  # ── GTK ──────────────────────────────────────────────────────────────────────
  # adw-gtk3 makes GTK3 honour libadwaita's named colours, so one css covers both.

  gtk = let
    css = ''
      @define-color accent_color #${c.amber};
      @define-color accent_bg_color #${c.amber};
      @define-color accent_fg_color #${c.bg};
      @define-color window_bg_color #${c.bg};
      @define-color window_fg_color #${c.fg};
      @define-color view_bg_color #${c.bg};
      @define-color view_fg_color #${c.fg};
      @define-color headerbar_bg_color #${c.bgAlt};
      @define-color headerbar_fg_color #${c.fg};
      @define-color headerbar_backdrop_color #${c.bgAlt};
      @define-color sidebar_bg_color #${c.bgAlt};
      @define-color sidebar_backdrop_color #${c.bgAlt};
      @define-color sidebar_fg_color #${c.fg};
      @define-color card_bg_color #${c.bgAlt};
      @define-color card_fg_color #${c.fg};
      @define-color popover_bg_color #${c.bgAlt};
      @define-color popover_fg_color #${c.fg};
      @define-color dialog_bg_color #${c.bgAlt};
      @define-color dialog_fg_color #${c.fg};
      @define-color borders #${c.outline};
      @define-color destructive_color #${c.error};
      @define-color success_color #${c.sage};
    '';
  in {
    enable = true;
    theme = { name = "adw-gtk3-dark"; package = pkgs.adw-gtk3; };
    gtk3.extraCss = css;
    gtk4.extraCss = css;
  };

  dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";

  # ── Extra packages required by keybinds / scripts ────────────────────────────

  home.packages = with pkgs; [
    playerctl
    brightnessctl
    hyprpicker
    swaybg
    powermenu
    eww
    eww-toggle
    waybar-weather
    waybar-popover-module
    jq
    pulseaudio            # pactl client only; the server is PipeWire
    ddcutil               # external monitor brightness
    networkmanagerapplet  # nm-connection-editor
    proton-vpn-cli        # `protonvpn` connect/disconnect from the control center
    protonvpn-gui         # protonvpn-app, for picking servers
  ];
}
