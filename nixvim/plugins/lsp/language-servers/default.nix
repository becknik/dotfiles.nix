{
  lib,
  pkgs,
  css-variables-language-server,
  cooklang-language-server,
  ...
}:

{
  imports = [
    ./typescript.nix
    ./lua_ls.nix
    ./nix.nix
    ./tinymist.nix
  ];

  plugins.schemastore.enable = true;
  plugins.lspconfig.enable = true;

  lsp.servers = {
    typos_lsp.enable = true; # Source code spell checker for Visual Studio Code

    # I programmed in HTML stuff

    html.enable = true;
    #templ.enable = true; # HTML
    # lemminx.enable = true; # TODO fails to build on aarch64-darwin
    jsonls.enable = true;
    marksman.enable = true;
    taplo.enable = true; # TOML
    yamlls.enable = true;

    # CI/CD Stuff

    dockerls.enable = true;
    docker_compose_language_service.enable = true;
    gh_actions_ls.enable = true;
    gh_actions_ls.package = lib.mkForce (
      pkgs.buildNpmPackage rec {
        name = "gh-actions-language-server";
        packageName = "gh-actions-language-server";
        version = "0.3.58";
        src = (
          pkgs.fetchFromGitHub {
            owner = "actions";
            repo = "languageservices";
            rev = "release-v${version}";
            hash = "sha256-jvCxEtGIi1DJLXwKGnTbvegEDsyuTN5Box0rWsSPgM8=";
          }
        );
        npmWorkspace = "languageserver";
        # Upstream's committed package-lock.json is missing "resolved"/"integrity"
        # fields for ~350 transitive devDependencies (a known npm lockfile-v3 quirk),
        # which makes nixpkgs' npm deps prefetcher skip them, causing a network
        # request (and ENOTCACHED failure) during the sandboxed build for packages
        # like yocto-queue. Swap in a lockfile with those fields filled in.
        postPatch = ''
          cp ${./gh-actions-language-server-package-lock.json} package-lock.json
        '';
        npmDepsFetcherVersion = 2;
        npmDepsHash = "sha256-71MieG4AYGRVVYVH6ulXR76NN6vUvnzTDdPFD0eIrAw=";

        # `languageserver` depends on its sibling workspaces (expressions,
        # workflow-parser, languageservice) as plain npm dependencies, not TS
        # project references, so `tsc --build` won't compile them on its own.
        # Build them first so their dist/ output exists before building languageserver.
        preBuild = ''
          npm run build --workspace=expressions --workspace=workflow-parser --workspace=languageservice
        '';

        npmBuildScript = "build";

        # npmInstallHook only packs+copies the `languageserver` workspace's files
        # directly into packageOut, but its node_modules still contains symlinks
        # to itself and its sibling workspaces above (npm workspaces hoist them as
        # `node_modules/@actions/<pkg> -> ../../<pkg>`). Mirror those packages'
        # build output into the expected sibling paths so the symlinks resolve
        # instead of dangling (which fixupPhase's noBrokenSymlinks check rejects).
        postInstall = ''
          pkgRoot="$out/lib/node_modules/actions-languageservices"
          for pkg in expressions workflow-parser languageservice languageserver; do
            mkdir -p "$pkgRoot/$pkg"
            cp -r "$pkg/package.json" "$pkg/dist" "$pkgRoot/$pkg/"
          done
          cp -r languageserver/bin "$pkgRoot/languageserver/"

          # nvim-lspconfig's gh_actions_ls config hardcodes `gh-actions-language-server`
          # as the command (matching the lttb/gh-actions-language-server wrapper package),
          # but this package only ships a bin named `actions-languageserver`. Alias it.
          ln -s actions-languageserver "$out/bin/gh-actions-language-server"
        '';
      }
    );

    # Domain-specific Scripting Stuff

    sqls.enable = true;
    texlab.enable = true;
    bashls.enable = true;

    # General Scripting Stuff
    basedpyright.enable = true;

    # Frontend Stuff
    cssls.enable = true;
    # newer than the version in vsocde-languageservers-extracted
    # https://github.com/microsoft/vscode-css-languageservice
    cssls.package = pkgs.buildNpmPackage rec {
      name = "vscode-css-languageservice";
      packageName = "vscode-css-languageservice";
      version = "6.3.10";
      src = (
        pkgs.fetchFromGitHub {
          owner = "microsoft";
          repo = "vscode-css-languageservice";
          rev = "v${version}";
          hash = "sha256-qge3QBsExNL3FTTD3PdK+pl0BSPquBQJrb4MI6VQbN4=";
        }
      );
      npmDepsHash = "sha256-H77mfAC5RfQidF/u7begp5BxDgh4tYL98Rhif4DLfF8=";
      npmBuildScript = "test";
    };
    tailwindcss.enable = true;

    eslint.enable = true;
    eslint.config.settings.codeActionOnSave.enable = true;
    stylelint_lsp.enable = true;

    ## Frameworks
    astro.enable = true;
    svelte.enable = true;
    vue_ls.enable = true;

    # Backend Stuff

    clangd.enable = true;
    rust_analyzer.enable = true;
    hls.enable = true;
    # zls.enable = true;
    gopls.enable = true;
  };

  plugins.lsp.servers = {
    gh_actions_ls.enable = true;
    gh_actions_ls.package = null;

    cssmodules_ls.enable = true;
    cssmodules_ls.onAttach.function = /* lua */ ''
      -- avoid accepting `definitionProvider` responses from this LSP
      client.server_capabilities.definitionProvider = false
    '';
    # https://github.com/antonk52/cssmodules-language-server
    cssmodules_ls.package = pkgs.buildNpmPackage rec {
      name = "cssmodules-language-server";
      packageName = "cssmodules-language-server";
      version = "1.5.2";
      src = (
        pkgs.fetchFromGitHub {
          owner = "antonk52";
          repo = "cssmodules-language-server";
          rev = "v${version}";
          hash = "sha256-9RZNXdmBP4OK7k/0LuuvqxYGG2fESYTCFNCkAWZQapk=";
        }
      );
      npmDepsHash = "sha256-1CnCgut0Knf97+YHVJGUZqnRId/BwHw+jH1YPIrDPCA=";
      # npmBuildScript = "test";
    };

    css_variables.enable = true;
    css_variables.package = css-variables-language-server;
  };
}
