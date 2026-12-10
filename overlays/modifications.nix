{ inputs, ... }:

final: prev: {
  ripgrep = prev.ripgrep.overrideAttrs (old: {
    doCheck = false;
    doInstallCheck = false;
  });

  oh-my-zsh-git = prev.pkgs.oh-my-zsh.overrideAttrs (
    with inputs;
    oldAttrs: {
      name = "oh-my-zsh-git";
      version = ohmyzsh.rev;
      src = ohmyzsh;
    }
  );

  pure-prompt-patched = prev.unstable.pure-prompt.overrideAttrs (oldAttrs: {
    patches = [ ./modifications/pure-prompt.patch ];
  });

  # FIXME: this is broken & not fixed rn
  fzf-git-sh-patched = prev.unstable.fzf-git-sh.overrideAttrs (oldAttrs: {
    src = prev.fetchFromGitHub {
      owner = "junegunn";
      repo = "fzf-git.sh";
      rev = "6df84d71fe8b532b6e1d7c4a754ea6c7c032f553";
      sha256 = "13kravicdhcq30n810cw3lv890q0hba44ic804zl8dmzjd73wvql";
    };
    version = "unstable-2024-07-05";
  });

  zsh-forgit-patched = prev.zsh-forgit.overrideAttrs (oldAttrs: {
    src = prev.fetchFromGitHub {
      owner = "wfxr";
      repo = "forgit";
      rev = "8b60a899f49839992cb11a34a0dc7e562a71a0d4";
      sha256 = "0wlv3m79kskc4zz8iv5yv07gxraga34xm3qpxabpf11mxq92f27i";
    };
    version = "unstable-2024-08-15";
    postPatch = ''
      sed -i "/# determine installation path/,/fi/d" forgit.plugin.zsh
      substituteInPlace forgit.plugin.zsh \
        --replace "\$FORGIT_INSTALL_DIR/bin/git-forgit" "$out/bin/git-forgit"
    '';
    installPhase = (
      builtins.replaceStrings
        [ "install -D completions/git-forgit.zsh $out/share/zsh/zsh-forgit/git-forgit.zsh\n" ]
        [ "" ]
        oldAttrs.installPhase
    );
  });

  vesktop = prev.vesktop.override {
    withMiddleClickScroll = true;
    withSystemVencord = true;
  };

  # Fixes

  # FIXME remove when tests are working again
  gxml = prev.gxml.overrideAttrs (oldAttrs: {
    doCheck = false;
  });
  brscan5 = prev.brscan5.overrideAttrs (old: rec {
    version = "1.5.1-0";

    src =
      {
        "x86_64-linux" = prev.fetchurl {
          url = "https://download.brother.com/welcome/dlf104033/brscan5-${version}.amd64.deb";
          hash = "sha256-f/G+bkBycoQ7Qd2/BYieoQzxa4MHKkKfj7RD9N2kGtg=";
        };
      }
      ."${prev.stdenv.hostPlatform.system}"
        or (throw "Unsupported system: ${prev.stdenv.hostPlatform.system}");

    postPatch =
      let
        system = prev.stdenv.hostPlatform.system;
        myPatchElf = file: ''
          patchelf --set-interpreter \
            ${prev.stdenv.cc.libc}/lib/ld-linux${prev.lib.optionalString prev.stdenv.hostPlatform.is64bit "-x86-64"}.so.2 \
            ${file}
        '';
        patchOffsetBytes =
          if system == "x86_64-linux" then 87056 else throw "Unsupported system: ${system}";
      in
      ''
        ${myPatchElf "opt/brother/scanner/brscan5/brsaneconfig5"}
        ${myPatchElf "opt/brother/scanner/brscan5/brscan_cnetconfig"}
        ${myPatchElf "opt/brother/scanner/brscan5/brscan_gnetconfig"}

        for file in opt/brother/scanner/brscan5/*.so.* opt/brother/scanner/brscan5/brscan_[cg]netconfig; do
          if ! test -L $file; then
            patchelf --set-rpath ${prev.lib.makeLibraryPath old.buildInputs} $file
          fi
        done

        printf '/etc/opt/brother/scanner/models\x00' | dd of=opt/brother/scanner/brscan5/libsane-brother5.so.1.0.7 bs=1 seek=${toString patchOffsetBytes} conv=notrunc

        sed -i -e '/^SYSFS/d' opt/brother/scanner/brscan5/udev-rules/*.rules
      '';

    installPhase =
      builtins.replaceStrings [ "libLxBsScanCoreApi.so.3.2.0" ] [ "libLxBsScanCoreApi.so.3.2.1" ]
        old.installPhase;
  });

  # `vscode-langservers-extracted` bundles the css/html/json language servers via
  # `npx babel`, which produces hybrid CJS+ESM files: they use `require(...)` at the
  # top but also reference `import.meta.url` / `import.meta.dirname`. Node 22+ detects
  # the ESM-only `import.meta` syntax and loads these files as ES modules, where
  # `require` is undefined -> the server crashes immediately with
  # `ReferenceError: require is not defined in ES module scope` (exit code 1, signal 0).
  # In Neovim's lsp.log this surfaces as a giant dump of the minified server source
  # followed by `Node.js v<version>`.
  #
  # Fix: rewrite the ESM-only `import.meta.*` references to their CJS equivalents so
  # Node loads the files as plain CommonJS, and rename them to `.cjs` to make the
  # intent explicit. The `eslint` server is pure CJS already and is left untouched.
  # Upstream is unmaintained (last release 4.10.0, 2024), so this is patched locally.
  vscode-langservers-extracted = prev.vscode-langservers-extracted.overrideAttrs (old: {
    preInstall = (old.preInstall or "") + ''
      # Only the babel-generated css/html/json server mains use `import.meta`.
      for entry in \
        lib/css-language-server/node/cssServerMain.js \
        lib/html-language-server/node/htmlServerMain.js \
        lib/json-language-server/node/jsonServerMain.js
      do
        [ -f "$entry" ] || continue
        # `import.meta.url`     -> a `file://` URL, which is what `createRequire` expects
        substituteInPlace "$entry" \
          --replace "import.meta.url" "require(\"url\").pathToFileURL(__filename).href"
        # `import.meta.dirname` -> the CJS directory of the current file
        substituteInPlace "$entry" \
          --replace "import.meta.dirname" "__dirname"
        # Force CommonJS loading so Node never routes through `loadESMFromCJS`.
        mv "$entry" "''${entry%.js}.cjs"
      done

      # Point the bin shims at the renamed `.cjs` entry files.
      substituteInPlace bin/vscode-css-language-server \
        --replace "cssServerMain.js" "cssServerMain.cjs"
      substituteInPlace bin/vscode-html-language-server \
        --replace "htmlServerMain.js" "htmlServerMain.cjs"
      substituteInPlace bin/vscode-json-language-server \
        --replace "jsonServerMain.js" "jsonServerMain.cjs"
    '';
  });

  # Own Packages

  ## Linux Kernel

  linux_xanmod_stable_patched_dnix = prev.pkgs.linuxPackagesFor (
    prev.pkgs.linux_xanmod_stable.override (
      old: with prev.lib; {

        # TODO https://aur.archlinux.org/cgit/aur.git/tree/PKGBUILD?h=linux-clear
        kernelPatches = [ ];

        # Maybe interesting: https://discourse.nixos.org/t/overriding-nativebuildinputs-on-buildlinux/24934
        structuredExtraConfig = with kernel; {
          # https://github.com/NixOS/nixpkgs/blob/master/pkgs/os-specific/linux/kernel/xanmod-kernels.nix
          # https://github.com/NixOS/nixpkgs/blob/master/pkgs/os-specific/linux/kernel/common-config.nix
          DEBUG_KERNEL = mkDefault no;
          NUMA = mkDefault no;
          WINESYNC = no;

          MRAPTORLAKE = yes;
        };
        # Disable errors in console compilation log
        ignoreConfigErrors = true;
      }
    )
  );

  # https://wiki.archlinux.org/title/ASUS_Zenbook_UM3402YA
  linux_xanmod_stable_patched_lnix = prev.pkgs.linuxPackagesFor (
    prev.pkgs.linux_xanmod_stable.override (
      old: with prev.lib; {
        kernelPatches = [ ];
        structuredExtraConfig = with kernel; {
          DEBUG_KERNEL = mkDefault no;
          NUMA = mkDefault no;
          WINESYNC = no;

          MZEN3 = yes;
        };
        ignoreConfigErrors = true;
      }
    )
  );
}
