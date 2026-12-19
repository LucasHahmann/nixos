# Lokale KI: Qwen3.5-9B über llama.cpp (Vulkan, RX 6700 XT)
#
#   qwen start [modell]   Server starten (Standard: original), Chat unter http://localhost:8080
#   qwen stop             Server beenden, VRAM wieder frei
#   qwen status           läuft er gerade, und welches Modell?
#   qwen log              Logausgabe live verfolgen
#   qwen models           verfügbare Modelle anzeigen
#
# Es läuft immer nur ein Modell gleichzeitig (gleicher Port, VRAM reicht nur für eins).
# Der Dienst startet NICHT automatisch beim Hochfahren.
# Modelle (~7,5 GB je Stück) liegen in ~/.cache/huggingface/hub und werden beim ersten Start geladen.
{ pkgs, lib, ... }:

let
  port = "8080";

  # Name → Hugging-Face-Repo:Quantisierung
  models = {
    original = "unsloth/Qwen3.5-9B-GGUF:Q6_K";
    heretic = "llmfan46/Qwen3.5-9B-Ultra-Uncensored-Heretic-GGUF:Q6_K"; # abliteriert, weniger Ablehnungen
  };

  modelCases = lib.concatStrings (
    lib.mapAttrsToList (name: repo: ''
      ${name}) repo="${repo}" ;;
    '') models
  );

  # Wird vom Dienst qwen@<modell> aufgerufen.
  launcher = pkgs.writeShellScript "qwen-launch" ''
    case "$1" in
      ${modelCases}
      *) echo "Unbekanntes Modell: $1" >&2; exit 1 ;;
    esac
    exec ${pkgs.llama-cpp-vulkan}/bin/llama-server -hf "$repo" \
      -ngl 99 -c 65536 --jinja --host 127.0.0.1 --port ${port}
  '';

  qwen = pkgs.writeShellApplication {
    name = "qwen";
    runtimeInputs = [ pkgs.curl ];
    text = ''
      running() {
        systemctl --user list-units 'qwen@*' --state=active --no-legend --plain \
          | sed -n 's/^qwen@\([^.]*\)\.service.*/\1/p' | head -1
      }

      case "''${1:-status}" in
        start)
          model="''${2:-original}"
          case "$model" in
            ${lib.concatStringsSep " | " (lib.attrNames models)}) ;;
            *) echo "Unbekanntes Modell: $model (verfügbar: ${lib.concatStringsSep ", " (lib.attrNames models)})"; exit 1 ;;
          esac
          systemctl --user stop 'qwen@*'
          systemctl --user start "qwen@$model"
          echo -n "Qwen ($model) lädt (beim ersten Mal inkl. Download, ~7,5 GB)"
          for _ in $(seq 900); do
            if curl -sf localhost:${port}/health >/dev/null; then
              echo " – bereit: http://localhost:${port}"
              exit 0
            fi
            if ! systemctl --user is-active --quiet "qwen@$model"; then
              echo " – fehlgeschlagen, siehe: qwen log"
              exit 1
            fi
            echo -n "."
            sleep 1
          done
          echo " – noch nicht bereit, siehe: qwen log"
          ;;
        stop)
          systemctl --user stop 'qwen@*'
          echo "Qwen beendet."
          ;;
        status)
          model="$(running)"
          if [ -z "$model" ]; then
            echo "aus"
          elif curl -sf localhost:${port}/health >/dev/null; then
            echo "läuft ($model) – http://localhost:${port}"
          else
            echo "startet gerade ($model) …"
          fi
          ;;
        log)
          journalctl --user -u 'qwen@*' -f
          ;;
        models)
          ${lib.concatStrings (lib.mapAttrsToList (n: r: ''
            echo "  ${n}  →  ${r}"
          '') models)}
          ;;
        *)
          echo "Benutzung: qwen start [${lib.concatStringsSep "|" (lib.attrNames models)}] | stop | status | log | models"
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

  # Vorlage: qwen@original, qwen@heretic, …  Kein wantedBy → nur per `qwen start`.
  systemd.user.services."qwen@" = {
    description = "Qwen3.5-9B %i (llama.cpp, Vulkan)";
    serviceConfig = {
      ExecStart = "${launcher} %i";
      Restart = "no";
    };
  };
}
