final: prev: {
  ripgrep = prev.ripgrep.overrideAttrs (old: {
    doCheck = false;
    doInstallCheck = false;
  });

  vimPlugins = prev.vimPlugins.extend (
    self: super: {
      otter-nvim = super.otter-nvim.overrideAttrs (old: {
        patches = old.patches or [ ] ++ [
          ./otter-filetype-alias-for-styled-components.patch
        ];
      });

      telescope-nvim = super.telescope-nvim.overrideAttrs (_oldAttrs: {
        patches = [ ./telescope-fname.patch ];
      });

      lspsaga-nvim = super.lspsaga-nvim.overrideAttrs (old: {
        patches = old.patches or [ ] ++ [
          ./lspsaga-line-diagnostics-fix.patch
        ];
      });

      glance-nvim = super.glance-nvim.overrideAttrs (old: {
        patches = old.patches or [ ] ++ [
          ./glance-otter-lsp-interplay.patch
        ];
      });

      indent-blankline-nvim = super.indent-blankline-nvim.overrideAttrs (oldAttrs: {
        src = prev.fetchFromGitHub {
          owner = "MomePP";
          repo = "indent-blankline.nvim";
          rev = "c3d7f63b5a625654b016c3ac2cbfb1f0ed02f028";
          sha256 = "sha256-WZP/GtR9dDtUuen3vEiS+aUUUikWOLCtBnDT9nqo9s4=";
        };

        patches = (oldAttrs.patches or [ ]) ++ [
          ./indent-blankline-error-fix.patch
        ];
      });

      blink-cmp =
        let
          blink-cmp = super.blink-cmp;

          blink-cmp-fuzzy-lib-native = blink-cmp.passthru.blink-fuzzy-lib.overrideAttrs (old: {
            patches = (old.patches or [ ]) ++ [
              ./blink-fuzzy-optimization.patch
            ];
            cargoPatches = (old.cargoPatches or [ ]) ++ [
              ./blink-fuzzy-optimization.patch
            ];

            cargoHash = "sha256-z8koRYVM9mkgKB6rdZAKIfjZfinVUUpYAW0IvPgmjZ4=";

            env = (old.env or { }) // {
              RUSTFLAGS = prev.lib.concatStringsSep " " [
                (old.env.RUSTFLAGS or "")
                "-C"
                "target-cpu=native"
              ];
            };
          });
        in
        blink-cmp.overrideAttrs (old: {
          preInstall =
            let
              ext = prev.stdenv.hostPlatform.extensions.sharedLibrary;
            in
            ''
              mkdir -p target/release
              ln -s ${blink-cmp-fuzzy-lib-native}/lib/libblink_cmp_fuzzy${ext} target/release/libblink_cmp_fuzzy${ext}
            '';
          passthru = old.passthru // {
            blink-fuzzy-lib = blink-cmp-fuzzy-lib-native;
          };
        });
    }
  );
}
