{ pkgs, inputs, config, ... }: {
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;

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
    firefox
    microsoft-edge
    teams-for-linux
    nautilus
    yazi
    qemu
    quickemu
    quickgui
    spice
    virt-viewer
    obsidian
    pavucontrol
    libnotify
    zathura
    imv
    equibop
    fastfetch
    spotify
    inputs.rose-pine-hyprcursor.packages.${pkgs.system}.default
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
    gimp
    inputs.helium.packages.${system}.default
    fzf
    ripgrep
    slack
  ];

  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep-since 4d --keep 3";
    flake = "${config.users.users.nate.home}/.config/nixos";
  };


  services.ollama = {
  enable = true;
  package = pkgs.ollama-rocm;
  host = "0.0.0.0";          # bind all interfaces; firewall restricts to tailnet
  port = 11434;
  loadModels = [ "qwen2.5:14b" ];
  environmentVariables = {
    OLLAMA_CONTEXT_LENGTH = "32768";
    OLLAMA_FLASH_ATTENTION = "1";
    OLLAMA_KV_CACHE_TYPE = "q8_0";
    OLLAMA_KEEP_ALIVE = "30m";
    };
  };

  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 11434 ];
}
