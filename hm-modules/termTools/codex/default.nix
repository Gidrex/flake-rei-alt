# Codex CLI is system-managed; HM links the shared instructions and skills.
{ lib, pkgs, ... }:
let
  sharedSkills = import ../../../agents/skills.nix { inherit pkgs; };
  sharedContext = import ../../../agents/context.nix { inherit pkgs; };
in
{
  home.file = {
    ".codex/AGENTS.md".source = sharedContext;
  }
  // lib.mapAttrs' (name: source: lib.nameValuePair ".agents/skills/${name}" { inherit source; }) sharedSkills;
}
