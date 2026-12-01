{ inputs, config, ... }:

rec {
  default = final: prev: {
    lib = prev.lib // {
      custom = rec {
        # Source: https://github.com/NixOS/nixpkgs/issues/41251
        pow =
          n: i:
          if i == 1 then
            n
          else if i == 0 then
            1
          else
            n * pow n (i - 1);
      };

      d =
        pkgs: string:
        (builtins.readFile (
          pkgs.runCommandLocal "decoded.txt" {
            nativeBuildInputs = [ pkgs.coreutils ];
          } ''echo -n "${string}" | base64 -d > $out''
        ));
      c = l: builtins.concatStringsSep "" l;
    };
  };

  nixpkgs-unstable = final: _prev: {
    # Apply the overlays to the unstable nixpkgs import so that packages consumed by nixvim also receive them
    unstable = import inputs.nixpkgs-unstable {
      inherit config;
      system = final.system;
      overlays = [
        default
        modifications
        neovim
      ];
    };
  };

  # Brings in custom packages from '/pkgs', including unstable nixvim
  additions =
    final: _prev:
    import ../pkgs {
      pkgs = final;
      pkgs-unstable = final.unstable;
      nixvim' = inputs.nixvim.legacyPackages.${final.system};
      inputs = inputs;
    };

  # Use lix across the whole nix tool chain
  # Source https://lix.systems/add-to-config/#:~:text=Advanced%20change
  lix = (
    final: prev: {
      inherit (prev.lixPackageSets.stable)
        nixpkgs-review
        nix-eval-jobs
        nix-fast-build
        colmena
        ;
    }
  );

  modifications = (import ./modifications.nix { inherit inputs; });

  neovim = import ./neovim;
}
