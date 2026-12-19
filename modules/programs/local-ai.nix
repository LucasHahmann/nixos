# Lokale KI: Qwen3.5-9B über llama.cpp (Vulkan, RX 6700 XT)
#
#   qwen start    Server starten, Chat unter http://localhost:8080
#   qwen stop     Server beenden, VRAM wieder frei
#   qwen status   läuft er gerade?
#   qwen log      Logausgabe live verfolgen
#
# Der Dienst startet NICHT automatisch beim Hochfahren.
# Das Modell (~7,5 GB) liegt in ~/.cache/huggingface/hub.
{ pkgs, ... }:

let
  port = "8080";

  qwen = pkgs.writeShellApplication {
    name = "qwen";
    runtimeInputs = [ pkgs.curl ];
    text = ''
      case "''${1:-status}" in
        start)
          systemctl --user start qwen
          echo -n "Qwen lädt"
          for _ in $(seq 120); do
            if curl -sf localhost:${port}/health >/dev/null; then
              echo " – bereit: http://localhost:${port}"
              exit 0
            fi
            if ! systemctl --user is-active --quiet qwen; then
              echo " – fehlgeschlagen, siehe: qwen log"
              exit 1
            fi
            echo -n "."
            sleep 1
          done
          echo " – noch nicht bereit, siehe: qwen log"
          ;;
        stop)
          systemctl --user stop qwen
          echo "Qwen beendet."
          ;;
        status)
          if systemctl --user is-active --quiet qwen; then
            if curl -sf localhost:${port}/health >/dev/null; then
              echo "läuft – http://localhost:${port}"
            else
              echo "startet gerade …"
            fi
          else
            echo "aus"
          fi
          ;;
        log)
          journalctl --user -u qwen -f
          ;;
        *)
          echo "Benutzung: qwen start | stop | status | log"
          exit 1
          ;;
      esac
    '';
  };
in
{
  environment.systemPackages = [
    pkgs.llama-cpp-vulkan
    qwen
  ];

  # Kein wantedBy → wird nur per `qwen start` gestartet.
  systemd.user.services.qwen = {
    description = "Qwen3.5-9B (llama.cpp, Vulkan)";
    serviceConfig = {
      ExecStart = "${pkgs.llama-cpp-vulkan}/bin/llama-server -hf unsloth/Qwen3.5-9B-GGUF:Q6_K -ngl 99 -c 65536 --jinja --host 127.0.0.1 --port ${port}";
      Restart = "no";
    };
  };
}
