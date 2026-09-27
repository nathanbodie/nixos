{ pkgs, ... }:
let
  clipssh = pkgs.stdenv.mkDerivation {
    pname = "clipssh";
    version = "1.0.0";
    src = pkgs.fetchFromGitHub {
      owner = "samuellawrentz";
      repo = "clipssh";
      rev = "6c80d75abe64d928fc20c8cdb27b6839daa5dfe8";
      hash = "sha256-iT54ERj4bL3QlAKDs0tUNITlIHIT6MHs8SN9w3GdnwE=";
    };
    nativeBuildInputs = [ pkgs.makeWrapper ];
    installPhase = ''
      install -Dm755 clipssh $out/bin/clipssh
      wrapProgram $out/bin/clipssh \
        --prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.wl-clipboard pkgs.openssh ]}
    '';
  };
in
{
  imports = [
    ../../modules/home/base.nix
    ../../modules/home/desktop.nix
    ../../modules/home/media.nix
    ../../modules/home/sync.nix
  ];

  home.username = "nate";
  home.homeDirectory = "/home/nate";
  home.stateVersion = "25.11";

  home.enableNixpkgsReleaseCheck = false;

  home.packages = with pkgs; [
    opencode
    code-cursor  # Cursor desktop app (https://cursor.com)
    zk           # zettelkasten note CLI (https://github.com/zk-org/zk)
    zoom-us
    clipssh
  ];
}
