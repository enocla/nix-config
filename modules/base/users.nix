{
  lib,
  pkgs,
  host,
  ...
}: let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  # On NixOS the login shell is bash, which execs fish for interactive
  # sessions (see modules/nixos/users.nix). fish buffers non-tty stdin until
  # EOF, so tools that drive the login shell over a pipe (VS Code Remote-SSH)
  # hang if fish is the login shell.
  shell =
    if isDarwin
    then "${pkgs.fish}/bin/fish"
    else pkgs.bash;
in {
  environment.shells = [shell];

  users.users.${host.username} = {
    home = lib.mkDefault host.homeDirectory;
    description = host.username;
    inherit shell;
  };
}
