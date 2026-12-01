{
  inputs,
  pkgs,
  ...
}:

{
  imports = [
    ./proglangs.nix # Installation of some programming languages

    ./git.nix
    ./ssh.nix
  ];

  programs = {
    # DirEnv Setup
    direnv = {
      enable = true; # nix-direnv gets enabled automatically in NixOS - but not in home-manager...
      nix-direnv.enable = true;
      enableZshIntegration = true;
    };
  };

  # Manual Installations
  home.packages =
    with pkgs;
    let
      mkWhenNotDarwin = pkg: (if pkgs.stdenv.isDarwin then pkgs.hello else pkg);

      jetbrainsTools =
        # not using unstable.jetbrains-toolbox because it depends on too much & I'm not using it that often
        lib.lists.optionals (!pkgs.stdenv.isDarwin) [ jetbrains-toolbox ] # used for experiments
        ++ lib.lists.optionals (!pkgs.stdenv.isDarwin) [ android-tools ];

      llmPkgs = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

      t3code' = llmPkgs.t3code.override {
        providerPackages = [
          llmPkgs.claude-code
          llmPkgs.codex
        ];
      };

      t3code-desktop' = llmPkgs.t3code-desktop.override {
        t3code = t3code';
      };

    in
    jetbrainsTools
    ++ [
      (mkWhenNotDarwin unstable.vscode-fhs)

      devenv
      meld
      wiggle
      watchman # necessary for some npm scripts
      (if !pkgs.stdenv.isDarwin then distrobox else hello)

      ## agentic
      t3code'
      t3code-desktop'
      llmPkgs.codex

      ## Testing
      httpie
      (mkWhenNotDarwin pgadmin4-desktopmode)

      ## OCI Containers
      dive # https://github.com/wagoodman/dive
      trivy
      unstable.cook-cli

      ## Arduino
      (mkWhenNotDarwin arduino-cli)
      (mkWhenNotDarwin arduino-ide)
    ]
    ++ [ nixvim ];

  home.sessionVariables.EDITOR = "nvim";
}
