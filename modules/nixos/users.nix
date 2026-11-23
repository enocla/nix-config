{
  host,
  pkgs,
  ...
}: {
  users.users.${host.username} = {
    isNormalUser = true;
    extraGroups = ["docker" "keyd" "networkmanager" "wheel"];
  };

  # Login shell is bash (modules/base/users.nix); hand interactive sessions to
  # fish. Non-interactive sessions (scp, `ssh host cmd`, VS Code Remote-SSH)
  # stay in bash.
  programs.bash.interactiveShellInit = ''
    if [[ $(${pkgs.procps}/bin/ps --no-header --pid=$PPID --format=comm) != "fish" && -z ''${BASH_EXECUTION_STRING} ]]
    then
      shopt -q login_shell && LOGIN_OPTION='--login' || LOGIN_OPTION=""
      exec ${pkgs.fish}/bin/fish $LOGIN_OPTION
    fi
  '';
}
