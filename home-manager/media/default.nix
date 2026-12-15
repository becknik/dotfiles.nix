{
  pkgs,
  ...
}:

{
  imports = [
    ./browsers
    ./mail.nix
    ./thunderbird.nix

    ./gpg.nix
  ];

  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [ obs-backgroundremoval ];
  };

  # Sync
  programs.mpv.enable = true;

  home.packages =
    with pkgs;
    [
      ## Natural language
      hunspell
      hunspellDicts.de_DE
      hunspellDicts.en-us-large

      ## Daily Software
      unstable.obsidian
      logseq
      unstable.anki
      # https://github.com/alainm23/planify/issues/2232
      unstable.planify
      nextcloud-client # Basically redundant, but still necessary for .desktop file in NIX_PATH...

      ## Privacy
      keepassxc
      tor-browser
      gpa
      magic-wormhole
      qbittorrent-nox

      ## Chat Clients
      element-desktop
      telegram-desktop
      signal-desktop
      teams-for-linux
      vesktop

      unstable.protonmail-bridge
      unstable.protonmail-desktop
      unstable.proton-vpn-cli
      unstable.proton-drive-cli

      ## Media
      kooha
      crosspipe
      system-config-printer # graphical ui for CUPS
      yt-dlp
      media-downloader # for yt-dlp
      localsend

      ## Images
      krita
      (imagemagick.override {
        ghostscriptSupport = true;
      })

      ### PDF
      pdfarranger
    ]
    ++ (with pkgs.unstable; [
      wordcraft
      deckcraft
      gridcraft
      pdfcraft
      # TODO: comment in after 26.11 update
      # photocraft
      # vectorcraft
      # lightcraft
      # filmcraft
    ]);
}
