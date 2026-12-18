# Eval-level assertions for the shmulvim > djinn tree. Returns a derivation failing on any false check.
{ self, pkgs, home-manager }:
let
  lib = pkgs.lib;
  mkHm = extra: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      self.homeManagerModules.default
      {
        home.username = "tree-check";
        home.homeDirectory = "/home/tree-check";
        home.stateVersion = "25.05";
        programs.shmulvim.installPackage = true;
      }
      extra
    ];
  };
  extraOf = h: h.config.programs.shmulvim.extraConfig;
  names = h: map (p: p.name) h.config.home.packages;
  leaks = h: builtins.filter (n: builtins.match ".*(djinn|nvf).*" n != null) (names h);

  dflt = mkHm { };
  bridged = mkHm { programs.shmulvim.djinn.enable = true; };
  offOld = mkHm { programs.shmulvim.enable = false; programs.djinn.enable = true; };
  offNew = mkHm { programs.shmulvim.enable = false; programs.shmulvim.djinn.enable = true; };
  oldOn = mkHm { programs.djinn.enable = true; };
  forced = mkHm { programs.shmulvim.djinn.enable = true; programs.djinn.enable = lib.mkForce false; };
  keyed = mkHm { programs.djinn.enable = true; programs.djinn.api_key_file = "/run/agenix/djinn-deepseek"; };
  storeKey = mkHm { programs.djinn.api_key_file = "/nix/store/x"; };

  declared = map (o: o.name) (lib.optionAttrSetToDocList dflt.options.programs.shmulvim);
  fixture = lib.filter (s: s != "") (lib.splitString "\n" (builtins.readFile ./shmulvim-options.txt));

  checks = [
    { ok = !dflt.config.programs.djinn.enable; msg = "T1 default: programs.djinn.enable false"; }
    { ok = !(lib.hasInfix "djinn" (extraOf dflt)); msg = "T1 default: no djinn in extraConfig"; }
    { ok = bridged.config.programs.djinn.enable; msg = "T2 bridge on: programs.djinn.enable true"; }
    { ok = lib.hasInfix ''require("djinn")'' (extraOf bridged); msg = "T2 bridge on: extraConfig requires djinn"; }
    { ok = extraOf offOld == ""; msg = "T3 cascade (old spelling): extraConfig empty"; }
    { ok = leaks offOld == [ ]; msg = "T3 cascade (old spelling): no djinn/nvf package"; }
    { ok = leaks dflt != [ ]; msg = "T3 control: shmulvim on lists an nvf-matching package"; }
    { ok = !offNew.config.programs.djinn.enable; msg = "T3b cascade (new switch): programs.djinn.enable false"; }
    { ok = extraOf offNew == ""; msg = "T3b cascade (new switch): extraConfig empty"; }
    { ok = leaks offNew == [ ]; msg = "T3b cascade (new switch): no djinn/nvf package"; }
    { ok = lib.hasInfix ''require("djinn")'' (extraOf oldOn); msg = "T4 old spelling programs.djinn.enable effective"; }
    { ok = !forced.config.programs.djinn.enable && !(lib.hasInfix "djinn" (extraOf forced)); msg = "T4 mkForce false beats bridge"; }
    { ok = lib.hasInfix ''"api_key_file":"/run/agenix/djinn-deepseek"'' (extraOf keyed); msg = "T4 api_key_file path rendered"; }
    { ok = bridged.config.programs.djinn.api_key_file == null; msg = "T4 api_key_file null by default"; }
    { ok = !(builtins.tryEval storeKey.activationPackage.drvPath).success; msg = "T5a /nix/store api_key_file assertion fires"; }
    { ok = (builtins.tryEval keyed.activationPackage.drvPath).success; msg = "T5b runtime api_key_file evaluates to a generation"; }
    { ok = lib.all (n: lib.elem n declared) fixture; msg = "T5 every pre-existing programs.shmulvim option still declared"; }
    { ok = lib.sort (a: b: a < b) declared == lib.sort (a: b: a < b) (fixture ++ [ "programs.shmulvim.djinn.enable" ]); msg = "T5 option set is fixture plus djinn.enable only"; }
  ];
  bad = map (c: c.msg) (builtins.filter (c: !c.ok) checks);
in
pkgs.runCommand "shmulvim-djinn-tree" { } ''
  ${lib.optionalString (bad != [ ]) ''
    printf '%s\n' ${lib.escapeShellArg (lib.concatStringsSep "\n" bad)} >&2
    exit 1
  ''}
  echo "ok: ${toString (builtins.length checks)} checks" > $out
''
