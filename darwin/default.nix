{ userName, pkgs, ... }:

{
  system.stateVersion = 5;

  environment.variables."FLAKE_NIXOS_HOST" = "wnix";
  environment.variables."HOMEBREW_AUTO_UPDATE_SECS" = builtins.toString (16 * 60 * 60);
  system.primaryUser = userName;
  nix = {
    package = pkgs.lixPackageSets.stable.lix;

    settings = {
      experimental-features = [
        "nix-command" # Enables some useful tools like the `nix edit '<nixpkgs>' <some-package-name>`
        "flakes"
      ];
    };

    gc.automatic = true;
    optimise.automatic = true;
    settings = {
      max-jobs = 3;
      cores = 4;
      trusted-users = [
        "root"
        userName
      ];
    };
  };

  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      # https://github.com/nix-darwin/nix-darwin/issues/1787
      # cleanup = "zap";
      # extraFlags = [ "--force-cleanup" ];
    };
    # nix packages sadly not working with x86_64-darwin
    # brew tap homebrew/cask-fonts
    casks = [
      "ungoogled-chromium"
      "font-fira-code-nerd-font"
      "font-fira-code"
      "logseq"
    ];
  };

  # not working in user-mode
  /*
    system.defaults = {
      universalaccess = {
        reduceTransparency = true;
        reduceMotion = true;
      };
      NSGlobalDomain = {
        NSAutomaticWindowAnimationsEnabled = false;
        NSScrollAnimationEnabled = true;
      };
      dock.launchanim = false;

      dock.autohide = true;
    };
  */
}
