# quota-wait (`programs.pi.quotaWait`): off by default; on, its settings file
# <agentDir>/quota-wait/settings.json, `settings` with `enabled = true`. The pi module alone
# (./lib.nix). Wired by ./default.nix as pi-setup-quota-wait-module.
{
  lib,
  piLib,
}: let
  inherit (piLib) mkAssertionCheck piFixtureWith piFailedWith bridge piEconomicsStub;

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
  entry = enabled.programs.pi.extensions.quota-wait;
  linkOf = dir: h: let
    f = (files h)."${dir}/extensions/quota-wait" or null;
  in
    if f == null
    then null
    else "${f.source}";
  src = enabled.programs.pi.quotaWait.src;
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
    {
      condition =
        {inherit (entry) path checkPath input forChildren;}
        == {
          path = "${src}/extensions/quota-wait";
          checkPath = "${src}/extensions/quota-wait/index.ts";
          input = "pi-quota-wait";
          forChildren = true;
        }
        && linkOf ".pi/agent" enabled == "${src}/extensions/quota-wait"
        && linkOf "custom/agent" custom == "${src}/extensions/quota-wait"
        && linkOf ".pi/agent" custom == null;
      message = "quota-wait: on, the registry entry (path, checkPath, input, for children) is linked under agentDir";
    }
    {
      condition =
        piFailedWith {
          programs.pi.quotaWait = {
            enable = true;
            src = ./.;
          };
        }
        == ["pi-setup: extension 'quota-wait' not found at ${./.}/extensions/quota-wait/index.ts; the pi-quota-wait input may have renamed or removed it."];
      message = "quota-wait: a source without the extension fails the existence assertion, which names the input";
    }
    {
      # Alone, the actor's children list names the link; with the economics bridge it is the economics
      # module's list and the entry is forwarded, not linked here.
      condition = let
        both = extra:
          piFixtureWith {
            imports = [extra];
            programs.pi.quotaWait.enable = true;
            programs.pi.actorSubagents.enable = true;
          };
        together = both {};
        kids = ["/x/agent/extensions/b" "/x/agent/extensions/quota-wait"];
        h = both {
          imports = [bridge piEconomicsStub];
          programs.piEconomics.childExtensions = kids;
        };
        forwarded = h.programs.piEconomics.extensions.quota-wait;
      in
        lib.elem "${together.home.homeDirectory}/.pi/agent/extensions/quota-wait" together.programs.pi.actorSubagents.childExtensions
        && {inherit (forwarded) path checkPath input forChildren;} == {inherit (entry) path checkPath input forChildren;}
        && linkOf ".pi/agent" h == null
        && h.programs.pi.actorSubagents.childExtensions == kids;
      message = "quota-wait: the actor's children list names the link; with the economics bridge the entry is forwarded for children, not linked here";
    }
  ]
