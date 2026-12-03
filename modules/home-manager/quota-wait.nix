# quota-wait (`programs.pi.quotaWait`): an extension that turns an exhausted subscription quota
# window into a timed pause and resume. Off by default; on, its settings file
# <agentDir>/quota-wait/settings.json (`settings` with `enabled = true`; the extension validates it
# and reads it once per process), and the registry entry `quota-wait`, loaded by children too. Nix-only:
# the render never maps it into the pi package.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.pi;
  q = cfg.quotaWait;
in {
  options.programs.pi.quotaWait = {
    enable = lib.mkEnableOption "quota-wait: an exhausted subscription quota window with a known reset becomes a timed pause and resume instead of a failed run";

    src = lib.mkOption {
      type = lib.types.path;
      internal = true;
      description = "The pi-quota-wait source: what the existence assertion probes and the registry entry links.";
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf (pkgs.formats.json {}).type;
      default = {};
      example = {
        maxWaitMs = 3600000;
        usageProbe = true;
      };
      description = ''
        Merged into `<agentDir>/quota-wait/settings.json`, next to `enabled = true`, which
        `enable` owns. The keys, their defaults and ranges are the extension's
        (the settings page of pi-quota-wait, https://github.com/GRBurst/pi-quota-wait); an invalid
        file switches the extension off.
      '';
    };
  };

  config = lib.mkIf (cfg.enable && q.enable) {
    assertions = [
      {
        assertion = !(q.settings ? enabled);
        message = "pi-setup: programs.pi.quotaWait.settings.enabled is set by programs.pi.quotaWait.enable";
      }
    ];

    # One writer; literal text, so the checks read it back with fromJSON.
    home.file."${cfg.agentDir}/quota-wait/settings.json".text =
      builtins.toJSON (q.settings // {enabled = true;});

    programs.pi.extensions.quota-wait = {
      path = "${q.src}/extensions/quota-wait";
      checkPath = "${q.src}/extensions/quota-wait/index.ts";
      input = "pi-quota-wait";
      # Children hit the same quota window: they wait with the parent.
      forChildren = true;
      description = "Turns an exhausted subscription quota window with a known reset into a timed pause and resume: holds the failed turn, waits for the reset, resumes without an extra transcript message.";
    };
  };
}
