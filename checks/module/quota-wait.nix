# quota-wait (`programs.pi.quotaWait`): off by default; on, its settings file
# <agentDir>/quota-wait/settings.json, `settings` with `enabled = true`. The pi module alone
# (./lib.nix). Wired by ./default.nix as pi-setup-quota-wait-module.
{
  lib,
  piLib,
}: let
  inherit (piLib) mkAssertionCheck piFixtureWith piFailedWith;

  on = extra:
    piFixtureWith {
      imports = [extra];
      programs.pi.quotaWait.enable = true;
    };
  alone = piFixtureWith {};
  enabled = on {};
  custom = on {
    programs.pi.agentDir = "custom/agent";
    programs.pi.quotaWait.settings.maxWaitMs = 3600000;
  };

  files = h: lib.mapAttrs' (_: f: lib.nameValuePair f.target f) h.home.file;
  textAt = target: h: ((files h).${target} or {text = null;}).text;
  hasFileUnder = dir: h: lib.any (lib.hasPrefix "${dir}/quota-wait/") (lib.attrNames (files h));
in
  mkAssertionCheck "pi-setup-quota-wait-module" [
    {
      condition =
        !alone.programs.pi.quotaWait.enable
        && !(alone.programs.pi.extensions ? quota-wait)
        && !(hasFileUnder ".pi/agent" alone);
      message = "quota-wait: off by default: no settings file, no registry entry";
    }
    {
      condition =
        builtins.fromJSON (textAt ".pi/agent/quota-wait/settings.json" enabled) == {enabled = true;};
      message = "quota-wait: on, the settings file is {\"enabled\":true}";
    }
    {
      condition =
        builtins.fromJSON (textAt "custom/agent/quota-wait/settings.json" custom)
        == {
          enabled = true;
          maxWaitMs = 3600000;
        }
        && textAt ".pi/agent/quota-wait/settings.json" custom == null;
      message = "quota-wait: settings merge into the settings file, which follows agentDir";
    }
    {
      condition =
        piFailedWith {
          programs.pi.quotaWait = {
            enable = true;
            settings.enabled = false;
          };
        }
        == ["pi-setup: programs.pi.quotaWait.settings.enabled is set by programs.pi.quotaWait.enable"]
        && piFailedWith {programs.pi.quotaWait.enable = true;} == [];
      message = "quota-wait: setting settings.enabled fails the assertion; the default configuration fails none";
    }
  ]
