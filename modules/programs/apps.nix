# Alltagsprogramme
{ pkgs, config, ... }:

let
  # Einzelne Pakete, die es nur in nixos-unstable gibt (z.B. PhotoCraft).
  # Wird beim Rebuild höchstens stündlich neu geladen.
  unstable = import (fetchTarball "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz") {
    inherit (config.nixpkgs) config;
    system = pkgs.stdenv.hostPlatform.system;
  };
in
{
  programs.firefox.enable = true;

  # Standardprogramme für Videodateien
  xdg.mime.defaultApplications = {
    "video/mp4" = "vlc.desktop";
    # optional weitere Formate:
    "video/x-matroska" = "vlc.desktop"; # mkv
    "video/webm" = "vlc.desktop";
    "video/quicktime" = "vlc.desktop"; # mov
  };

  # MakeMKV braucht SCSI-Generic-Zugriff auf das optische Laufwerk
  boot.kernelModules = [ "sg" ];

  environment.systemPackages = with pkgs; [
    (symlinkJoin {
      name = "stoat-desktop";
      paths = [ stoat-desktop ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/stoat-desktop \
          --add-flags "--force-server=https://stoat.hahmann-trier.de"
      '';
    })
    element-desktop
    keepassxc
    rar
    discord
    vlc
    unstable.makemkv # DVD/Blu-ray rippen (stable-Hash von 1.18.4 kaputt)
    handbrake # Video-Transcoding
    filezilla
    btop
    pavucontrol
    kdePackages.kdenlive
    kdePackages.filelight
    kdePackages.elisa
    kdePackages.partitionmanager
    fastfetch
    trash-cli
    btrfs-progs
    thunderbird
    pika-backup
    siril
    podman-desktop
    unstable.photocraft # Bildbearbeitung (PSD), github.com/storytold/photocraft
    unstable.filmcraft
  ];
}
