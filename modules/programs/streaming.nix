# Streaming & Aufnahme: OBS, Stream Deck, Kameras, Videoschnitt
# Hardware: Elgato HD60 X, Razer Kiyo Pro, Elgato Stream Deck MK.2
{ config, pkgs, ... }:

{
  programs.obs-studio = {
    enable = true;
    # Virtuelle Kamera wird unten selbst eingerichtet (eigene Gerätenummer)
    enableVirtualCamera = false;
    plugins = with pkgs.obs-studio-plugins; [
      obs-vkcapture # Spielaufnahme (Vulkan/OpenGL)
      obs-pipewire-audio-capture # z.B. Discord als eigene Tonspur
    ];
  };

  # Virtuelle OBS-Kamera via v4l2loopback auf /dev/video10
  # (statt /dev/video1 – das belegt schon die Elgato)
  boot.kernelModules = [ "v4l2loopback" ];
  boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
  boot.extraModprobeConfig = ''
    options v4l2loopback devices=1 video_nr=10 card_label="OBS Cam" exclusive_caps=1
  '';
  security.polkit.enable = true; # OBS lädt das Modul bei Bedarf über pkexec

  # Razer Kiyo Pro (1532:0e05) friert nach einigen Sekunden ein, wenn USB-Stromsparen
  # aktiv ist: USB-3-Link-Power-Management (U1/U2) abschalten (Quirk "k" = NO_LPM) …
  boot.kernelParams = [ "usbcore.quirks=1532:0e05:k" ];
  # … und Autosuspend für die Kamera deaktivieren. Erst beim Binden von uvcvideo,
  # weil der Treiber beim Laden selbst wieder Autosuspend ("auto") einschaltet.
  #
  # Feste Gerätenamen für OBS (statt /dev/videoN, das sich je nach angesteckten
  # Geräten verschiebt). index 0 = eigentlicher Bildknoten, nicht der Metadaten-Knoten.
  services.udev.extraRules = ''
    SUBSYSTEM=="video4linux", ATTRS{idVendor}=="1532", ATTRS{idProduct}=="0e05", ATTR{index}=="0", SYMLINK+="video-kiyo"
    SUBSYSTEM=="video4linux", ATTRS{idVendor}=="0fd9", ATTR{index}=="0", SYMLINK+="video-elgato"
    ACTION=="bind", SUBSYSTEM=="usb", DRIVER=="uvcvideo", ATTRS{idVendor}=="1532", ATTRS{idProduct}=="0e05", RUN+="${pkgs.runtimeShell} -c 'echo on > /sys%p/../power/control'"
  '';

  # Stream Deck: KDE-Variante + udev-Regeln für den Gerätezugriff ohne root
  programs.streamcontroller.enable = true;

  environment.systemPackages = with pkgs; [
    obs-studio-plugins.obs-vkcapture # zusätzlich systemweit: Vulkan-Layer + `obs-gamecapture %command%`
    cameractrls # Kamera-Einstellungen (Kiyo Pro)
    kdePackages.kdenlive
    ffmpeg-full
  ];
}
