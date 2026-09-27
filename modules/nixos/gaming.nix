{ pkgs, inputs, ... }:
let
  dbd-map-overlay = pkgs.appimageTools.wrapType2 {
    pname = "dbd-map-overlay";
    version = "1.6.2";
    src = pkgs.fetchurl {
      url = "https://github.com/LucaFontanot/dbd-map-overlay/releases/download/v1.6.2/Dbd-Map-Overlay-1.6.2.AppImage";
      sha256 = "0whspll3yi87139s2ivz11prqpia2m6m18cnd8sxckg1vg0fbvgs";
    };
    extraInstallCommands =
      let
        extracted = pkgs.appimageTools.extract {
          pname = "dbd-map-overlay";
          version = "1.6.2";
          src = pkgs.fetchurl {
            url = "https://github.com/LucaFontanot/dbd-map-overlay/releases/download/v1.6.2/Dbd-Map-Overlay-1.6.2.AppImage";
            sha256 = "0whspll3yi87139s2ivz11prqpia2m6m18cnd8sxckg1vg0fbvgs";
          };
        };
      in
      ''
        install -Dm644 ${extracted}/usr/share/icons/hicolor/320x320/apps/dbd-map.png \
          $out/share/icons/hicolor/320x320/apps/dbd-map-overlay.png
        install -Dm644 ${extracted}/dbd-map.desktop \
          $out/share/applications/dbd-map-overlay.desktop
        sed -i \
          -e 's|Exec=AppRun|Exec=dbd-map-overlay|' \
          -e 's|Icon=dbd-map$|Icon=dbd-map-overlay|' \
          $out/share/applications/dbd-map-overlay.desktop
      '';
  };

in
{
  programs.steam = {
    enable = true;
    gamescopeSession.enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
  };
  programs.gamemode.enable = true;
  environment.etc."share/applications/steam.desktop" = {
    text = ''
      [Desktop Entry]
      Name=Steam
      Comment=Application for managing and playing games on Steam
      Exec=steam %U
      Icon=steam
      Terminal=false
      Type=Application
      Categories=Network;FileTransfer;Game;
      MimeType=x-scheme-handler/steam;x-scheme-handler/steamlink;
      PrefersNonDefaultGPU=false
      X-KDE-RunOnDiscreteGpu=false
      [Desktop Action Store]
      Name=Steam Store
      Exec=steam steam://store
      [Desktop Action Community]
      Name=Steam Community
      Exec=steam steam://url/SteamIDControlPage
    '';
  };
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
  };
  services.flatpak = {
    enable = true;
    packages = [ "app.twintaillauncher.ttl" "org.vinegarhq.Sober" ];
  };

  virtualisation.waydroid.enable = true;
  virtualisation.waydroid.package = pkgs.waydroid-nftables;
  services.udev.extraRules = ''
    # Wooting One Legacy
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff01", MODE:="0660", GROUP="input", TAG+="uaccess"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff01", MODE:="0660", GROUP="input", TAG+="uaccess"
    # Wooting One update mode
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="2402", MODE:="0660", GROUP="input", TAG+="uaccess"
    # Wooting Two Legacy
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff02", MODE:="0660", GROUP="input", TAG+="uaccess"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff02", MODE:="0660", GROUP="input", TAG+="uaccess"
    # Wooting Two update mode
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="2403", MODE:="0660", GROUP="input", TAG+="uaccess"
    # Generic Wooting devices
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="31e3", MODE:="0660", GROUP="input", TAG+="uaccess"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="31e3", MODE:="0660", GROUP="input", TAG+="uaccess"
    # EPOMAKER Split65 (QMK): raw-HID interface 1 (usage page 0xFF60) only, for EPOMAKER Hub / VIA over WebHID
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="342d", ATTRS{idProduct}=="e4c6", ENV{ID_USB_INTERFACE_NUM}=="01", MODE:="0660", GROUP="input"
  '';
  systemd.services.joystickwake = {
    description = "Prevent sleep while a joystick is in use";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.joystickwake}/bin/joystickwake";
      Restart = "on-failure";
    };
  };
  programs.appimage = {
    enable = true;
    binfmt = true;
  };
  environment.systemPackages = with pkgs; [
    dbd-map-overlay
    equibop
    lutris
    mangohud
    goverlay
    gamescope
    joystickwake
    lact
    vibrantlinux
    bolt-launcher
    prismlauncher
  ];
}
