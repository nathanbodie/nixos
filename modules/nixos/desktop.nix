{ pkgs, inputs, config, ... }: {
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;

  # DDC/CI access for external monitor brightness (ddcutil, used by eww).
  hardware.i2c.enable = true;

  # Secret Service provider; Proton VPN keeps its session in the keyring.
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.sddm.enableGnomeKeyring = true;

  security.polkit.enable = true;

  systemd.user.services.hyprpolkitagent = {
    description = "Hyprland Polkit Agent";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
      Restart = "on-failure";
    };
  };

  services.xserver.enable = true;
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = false;
    package = pkgs.kdePackages.sddm;
    theme = "";
  };

  services.gvfs.enable = true; # required for nautilus network tab

  programs.hyprland = {
    enable = true;
    withUWSM = true;
    package = pkgs.hyprland;
    portalPackage = pkgs.xdg-desktop-portal-hyprland;
  };

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      rocmPackages.clr
    ];
  };

  environment.sessionVariables = {
    AMD_VULKAN_ICD = "RADV";
    RADV_PERFTEST = "gpl";
  };

  hardware.uinput.enable = true;

  environment.systemPackages = with pkgs; [
    # terminals, browsers, comms → managed by HM (programs.ghostty, etc.)
    hyprcursor
    hyprshot
    nautilus
    yazi
    obsidian
    pavucontrol
    libnotify
    fastfetch
    spotify
    inputs.rose-pine-hyprcursor.packages.${pkgs.system}.default
    # Upstream flake sets passthru.ffmpegSupport, but wrapFirefox reads withFFmpeg,
    # so ffmpeg is left out and AAC/H.264 can't play (e.g. no audio on Twitter).
    (wrapFirefox
      (inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.zen-browser-unwrapped.overrideAttrs (old: {
        passthru = old.passthru // { withFFmpeg = true; };
      }))
      { pname = "zen-browser"; })
    gimp
    inputs.helium.packages.${system}.default
    firefox
    ripgrep
    slack
  ];

  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep-since 4d --keep 3";
    flake = "${config.users.users.nate.home}/.config/nixos";
  };
}
