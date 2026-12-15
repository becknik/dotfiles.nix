{ inputs, ... }:

final: prev: {
  oh-my-zsh-git = prev.pkgs.oh-my-zsh.overrideAttrs (
    with inputs;
    oldAttrs: {
      name = "oh-my-zsh-git";
      version = (ohmyzsh.rev or (ohmyzsh.sourceInfo.rev or "git"));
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

  # Own Packages

  ## Linux Kernel

  linux_xanmod_stable_patched_dnix = prev.linuxPackagesFor (
    prev.linux_xanmod_stable.override (old: {
      kernelPatches = (old.kernelPatches or [ ]) ++ [
        {
          name = "dnix-config";
          patch = null;
          structuredExtraConfig =
            with prev.lib;
            with prev.lib.kernel;
            let
              off = names: genAttrs names (_: mkForce unset);
            in
            {
              # Sources:
              # https://github.com/NixOS/nixpkgs/blob/master/pkgs/os-specific/linux/kernel/xanmod-kernels.nix
              # https://cateee.net/
              # TODO: https://aur.archlinux.org/cgit/aur.git/tree/PKGBUILD?h=linux-clear

              MRAPTORLAKE = yes;
              # This is purely to save memory - each supported CPU adds approximately sixteen kilobytes to the kernel image. (https://cateee.net/lkddb/web-lkddb/NR_CPUS.html)
              NR_CPUS = mkForce (freeform "24");
              NUMA = mkForce no;

              # Breaks bpftrace and sched_ext (scx) schedulers.
              DEBUG_INFO_NONE = yes;
              DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT = mkForce no;

              # GPU drivers I don't need
              DRM_AMDGPU = no;
              DRM_RADEON = no;
              DRM_NOUVEAU = no;
              DRM_XE = no; # Raptor Lake iGPU uses i915

              # Virtualization guest & specific hardware drivers
              XEN = mkForce no;
              HYPERV = mkForce no;
              KVM_AMD = no;
              INFINIBAND = mkForce no;
              STAGING = mkForce no; # Enables number of kernel drivers that are not the "normal" Linux kernel quality
              CHROME_PLATFORMS = mkForce no;
            }
            # Options common-config.nix sets that would fail once their parent is gone
            # https://github.com/NixOS/nixpkgs/blob/master/pkgs/os-specific/linux/kernel/common-config.nix
            // off [
              "CHROMEOS_LAPTOP"
              "CHROMEOS_PSTORE"
              "CHROMEOS_TBMC"
              "CROS_EC"
              "CROS_EC_I2C"
              "CROS_EC_ISHTP"
              "CROS_EC_LPC"
              "CROS_EC_SPI"
              "CROS_KBD_LED_BACKLIGHT"
              "DEBUG_INFO"
              "DEBUG_INFO_BTF"
              "DRM_AMDGPU_CIK"
              "DRM_AMDGPU_SI"
              "DRM_AMDGPU_USERPTR"
              "DRM_AMD_ACP"
              "DRM_AMD_DC_FP"
              "DRM_AMD_DC_SI"
              "DRM_AMD_ISP"
              "DRM_AMD_SECURE_DISPLAY"
              "DRM_HYPERV"
              "DRM_NOUVEAU_GSP_DEFAULT"
              "DRM_NOUVEAU_SVM"
              "FB_HYPERV"
              "HSA_AMD"
              "HSA_AMD_P2P"
              "HVC_XEN"
              "HVC_XEN_FRONTEND"
              "INFINIBAND_IPOIB"
              "INFINIBAND_IPOIB_CM"
              "KVM_AMD_SEV"
              "MODULE_ALLOW_BTF_MISMATCH"
              "NET_SCH_BPF"
              "NUMA_BALANCING"
              "PCI_XEN"
              "SCHED_CLASS_EXT"
              "STAGING_MEDIA"
              "SWIOTLB_XEN"
              "XEN_BACKEND"
              "XEN_BALLOON"
              "XEN_BALLOON_MEMORY_HOTPLUG"
              "XEN_DOM0"
              "XEN_EFI"
              "XEN_HAVE_PVMMU"
              "XEN_MCE_LOG"
              "XEN_PVH"
              "XEN_PVHVM"
              "XEN_SAVE_RESTORE"
              "XEN_SYS_HYPERVISOR"
            ];
        }
      ];
    })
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
