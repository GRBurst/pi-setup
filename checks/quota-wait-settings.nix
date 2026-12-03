# The settings file `programs.pi.quotaWait` writes is one quota-wait accepts: a fixture with every
# key overridden is rendered by the module and parsed by the extension's own `parseSettings`, run
# with bare node over the input's `core/settings.ts` (which imports nothing), and must come back as
# the values written. A fixture with `maxWaitMs = 0` must be refused, so the check cannot pass
# because the parser accepts anything.
{
  pkgs,
  lib,
  self,
  home-manager,
}: let
  piLib = import ./module/lib.nix {
    inherit pkgs lib home-manager;
    inputs = self.inputs;
    piWeb = ../packages/pi-web;
  };

  every = {
    providers = ["anthropic"];
    maxWaitMs = 3600000;
    marginMs = 1000;
    jitterMs = [500 2000];
    staggerMs = 250;
    leadTimeoutMs = 45000;
    maxWaitsPerRun = 2;
    usageProbe = true;
    resumeAfterRestart = true;
  };

  # The settings file's text of a fixture with `quotaWait.settings = s`.
  fileOf = name: s: let
    h = piLib.piFixtureWith {
      programs.pi.quotaWait = {
        enable = true;
        settings = s;
      };
    };
  in
    pkgs.writeText name h.home.file.".pi/agent/quota-wait/settings.json".text;
in
  pkgs.runCommand "quota-wait-settings" {nativeBuildInputs = [pkgs.nodejs];} ''
    node --experimental-strip-types --no-warnings --input-type=module - \
      ${self.inputs.pi-quota-wait}/extensions/quota-wait/core/settings.ts \
      ${fileOf "every.json" every} ${fileOf "bad.json" {maxWaitMs = 0;}} <<'JS'
    import { readFileSync } from "node:fs";
    import assert from "node:assert/strict";
    const [, , settingsTs, good, bad] = process.argv;
    const { parseSettings } = await import(settingsTs);
    const read = (f) => JSON.parse(readFileSync(f, "utf8"));
    const ok = parseSettings(read(good));
    assert.equal(ok.ok, true, "quota-wait-settings: the written file is refused: " + ok.reason);
    assert.deepEqual(
      { ...ok.settings },
      { ...read(good) },
      "quota-wait-settings: the parsed settings differ from the written file",
    );
    assert.equal(read(good).enabled, true, "quota-wait-settings: enabled is not true");
    const refused = parseSettings(read(bad));
    assert.equal(refused.ok, false, "quota-wait-settings: maxWaitMs = 0 was accepted");
    JS
    touch $out
  ''
