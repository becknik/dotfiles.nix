{
  description = "flake for nixos, nix-darwin & more I've running on my desktop & laptops";

  inputs = {
    flake-input-patcher.url = "github:jfly/flake-input-patcher";

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    lix = {
      # Keep this as a normal flake input so downstream overlays can read
      # `.rev`, which the Lix module expects during evaluation.
      url = "git+https://git.lix.systems/lix-project/lix.git?ref=main";
    };
    lix-module = {
      url = "git+https://git.lix.systems/lix-project/nixos-module.git?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.lix.follows = "lix";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    devenv = {
      url = "github:cachix/devenv";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:LnL7/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    systems.url = "github:nix-systems/default";

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.systems.follows = "systems";
    };
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin.url = "github:catppuccin/nix/release-26.05";

    # Libraries
    flockenzeit.url = "github:balsoft/Flockenzeit";
    # fork using ungoogled chromium
    nix-webapps.url = "github:becknik/nix-webapps";
    # Setting the browsers to unstable, just like I do in my home-manager derivation
    nix-webapps.inputs.nixpkgs.follows = "nixpkgs-unstable";

    # Other stuff
    ohmyzsh = {
      url = "github:ohmyzsh/ohmyzsh";
      flake = false;
    };
  };

  nixConfig = {
    allow-import-from-derivation = true;
    extra-substituters = [
      "https://devenv.cachix.org"
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  outputs =
    unpatchedInputs:
    let
      patcher = unpatchedInputs.flake-input-patcher.lib.x86_64-linux;

      # Make flake=false inputs look like regular flake inputs for the patcher,
      # while preserving the root self input and avoiding self-referential
      # sourceInfo values.
      normalizeInput =
        name: input:
        if name == "self" then
          input
        else if builtins.isAttrs input then
          let
            normalizedNestedInputs = builtins.mapAttrs (
              nestedName: nestedInput: normalizeInput nestedName nestedInput
            ) (input.inputs or { });

            inputWithMeta =
              if input ? sourceInfo then
                input
              else
                let
                  outPath = input.outPath or (toString input);
                in
                input
                // {
                  inherit outPath;
                  rev = input.rev or "unknown";
                  sourceInfo = {
                    inherit outPath;
                  };
                };
          in
          if normalizedNestedInputs == { } then
            inputWithMeta
          else
            inputWithMeta
            // {
              inputs = normalizedNestedInputs;
            }
        else
          let
            outPath = toString input;
          in
          {
            inherit outPath;
            rev = "unknown";
            sourceInfo = {
              inherit outPath;
            };
          };

      normalizedInputs = builtins.mapAttrs normalizeInput unpatchedInputs;

      inputs = patcher.patch {
        unpatchedInputs = normalizedInputs;
        flakePath = ./.;

        patchSpec = {
          nixvim.patches = [
            ./patches/nixvim/plugins-otter-on-attach.patch
          ];

          llm-agents.patches = [
            ./patches/llm-agents/t3cod-desktop-0.1.13.patch
          ];

          nixpkgs.patches = [
          ];
        };
      };

      inherit (inputs)
        self
        nixpkgs
        nixpkgs-unstable
        darwin
        home-manager
        ;

      systems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      stateVersion = "26.05";

      # Necessary e.g. for NixOS `config.system.autoUpgrade.flake` with `--commit-lockfile`
      mkFlakeDir =
        userName: config:
        (
          if builtins.hasAttr "users" config then
            "${config.users.users.${userName}.home}/devel/own/dotfiles.nix"
          else
            "${config.home.homeDirectory}/devel/own/dotfiles.nix"
        );

      # Default nixpkgs config
      config = {
        permittedInsecurePackages = [
          "electron-39.8.10"
          "pnpm-9.15.9"
        ];
        allowUnfreePredicate =
          pkg:
          builtins.elem (nixpkgs.lib.getName pkg) [
            "brgenml1lpr"
            "brscan5"
            "brscan5-etc-files"
            "joypixels"

            "obsidian"
            "google-chrome"

            "steam"
            "steam-unwrapped"
            "steam-original"
            "steam-run"

            "jetbrains-toolbox"
            "code"
            "vscode"
            "copilot-language-server"
            "blink-cmp-spell"
          ];
        joypixels.acceptLicense = true;
      };

      # `nixpkgs-unstable'` varies between hosts due to target platform modification config on `dnix`
      defaultOverlays =
        {
          nixpkgs-unstable' ? self.overlays.nixpkgs-unstable,
        }:
        with self.overlays;
        [
          default # Additions to `nixpkgs.lib`
          nixpkgs-unstable'
          modifications
          additions # contents of ./pkgs
        ]
        ++ (with inputs; [
          nix-webapps.overlays.lib
        ]);

      # Default system specialArgs
      args = userName: {
        # https://discourse.nixos.org/t/flakes-accessing-selfs-revision/11237/6
        inherit
          self
          inputs
          stateVersion
          userName
          mkFlakeDir
          ;
        inherit (inputs) flockenzeit;
      };

      # home-manager config generation function
      mkHomeManagerConf =
        {
          system,
          isLaptop,
          userName,
          ...
        }:
        {
          home-manager = {
            extraSpecialArgs = (args userName) // {
              inherit system isLaptop;
            };
            useGlobalPkgs = true;
            useUserPackages = true;

            # enabled for all users, not just one:
            sharedModules = with inputs; [
              sops-nix.homeManagerModules.sops
              nix-index-database.homeModules.nix-index
              catppuccin.homeModules.catppuccin
              inputs.zen-browser.homeModules.beta
            ];

            # home-manager on darwin doesn't support all options
            users.${userName} = nixpkgs.lib.concatStringsSep "/" [
              ./home-manager
              "users"
              (if inputs.nixpkgs.lib.strings.hasInfix "darwin" system then "darwin.nix" else "nixos.nix")
            ];
          };
        };
    in
    rec {
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixpkgs-fmt);

      # using standalone variant of nixvim to enable "bleeding edge" features & plugins, hence nixos stable stateVersion
      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system config;
            overlays = [ inputs.nix-webapps.overlays.lib ];
            # overlays = builtins.attrValues inputs.nix-webapps.overlays;
          };
          pkgs-unstable = import nixpkgs-unstable {
            inherit system config;
            overlays = with self.overlays; [
              default
              modifications
              neovim
            ];
          };
          nixvim' = inputs.nixvim.legacyPackages.${system};
        in
        import ./pkgs {
          inherit
            pkgs
            pkgs-unstable
            nixvim'
            inputs
            ;
        }
      );

      overlays = import ./overlays { inherit inputs config; };

      #nixosModules = import ./modules/nixos;
      #homeManagerModules = import ./modules/home-manager;

      nixosConfigurations.dnix =
        let
          system = "x86_64-linux";
          userName = "jnnk";
          isLaptop = false;
        in
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = (args userName) // {
            inherit isLaptop;
          };

          modules =
            with inputs.nixos-hardware.nixosModules;
            [
              common-cpu-intel
              common-pc
              common-pc-ssd
            ]
            ++ [
              inputs.disko.nixosModules.disko
              inputs.lix-module.nixosModules.default

              ./nixos
              ./nixos/dnix

              home-manager.nixosModules.home-manager
              (mkHomeManagerConf {
                inherit system userName isLaptop;
              })
              (
                { lib, pkgs, ... }@module-inputs:
                {
                  nixpkgs = {
                    inherit system config;
                    overlays = defaultOverlays { };
                  };
                }
              )

              inputs.catppuccin.nixosModules.catppuccin
            ];
        };

      nixosConfigurations.lnix =
        let
          system = "x86_64-linux";
          userName = "jnnk";
          isLaptop = true;
        in
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = (args userName) // {
            inherit isLaptop;
          };

          modules =
            with inputs.nixos-hardware.nixosModules;
            [
              common-cpu-amd
              common-cpu-amd-pstate
              common-pc-laptop
              common-pc-laptop-ssd
              #common-pc-laptop-acpi_call # "acpi_call makes tlp work for newer thinkpads"
              asus-battery
            ]
            ++ [
              (
                { lib, pkgs, ... }@module-inputs:
                {
                  nixpkgs = {
                    inherit system config;
                    overlays = defaultOverlays { };
                  };
                }
              )
              inputs.disko.nixosModules.disko
              inputs.lix-module.nixosModules.default
              ./nixos
              ./nixos/lnix
              home-manager.nixosModules.home-manager
              (mkHomeManagerConf {
                inherit system userName isLaptop;
              })
              inputs.catppuccin.nixosModules.catppuccin
            ];
        };

      darwinConfigurations.wnix =
        let
          system = "aarch64-darwin";
          userName = "jnnk";
          isLaptop = true;
        in
        darwin.lib.darwinSystem {
          inherit system;
          specialArgs = (args userName);

          modules = [
            home-manager.darwinModules.home-manager

            (
              { lib, pkgs, ... }@module-inputs:
              {
                nixpkgs = {
                  inherit system config;
                  overlays = with self.overlays; [
                    (final: _prev: {
                      unstable = import inputs.nixpkgs-unstable {
                        inherit config;
                        system = final.system;
                        overlays = with self.overlays; [
                          default
                          neovim
                        ];
                      };
                    })
                    # error: A definition for option `nixpkgs.overlays."[definition 1-entry 1]"' is not of type `nixpkgs overlay'. Definition values:
                    # - In `<unknown-file>'
                    #nixpkgs-unstable
                    default
                    modifications
                    additions
                  ];
                };
              }
            )
            ./darwin

            home-manager.darwinModules.home-manager
            (mkHomeManagerConf {
              inherit system userName isLaptop;
            })
          ];
        };

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = inputs.devenv.lib.mkShell {
            inherit inputs pkgs;
            modules = [
              (
                { pkgs, config, ... }:
                {
                  # Explicitly set the root for pure flake evaluation. This is
                  # required by devenv when the shell is evaluated by direnv/nh in
                  # pure mode.
                  devenv.root = toString ./.;

                  # https://devenv.sh/guides/using-with-flakes/
                  # https://devenv.sh/reference/options/
                  # https://github.com/expipiplus1/update-nix-fetchgit
                  packages = [ pkgs.update-nix-fetchgit ];

                  languages.nix.enable = true;

                  # https://devenv.sh/reference/options/#git-hookshooks
                  git-hooks.hooks = {
                    nixfmt.enable = true;
                  };

                  scripts.update-fetchgit.exec = builtins.readFile ./update-fetchgit.sh;
                }
              )
            ];
          };
        }
      );
    };
}
