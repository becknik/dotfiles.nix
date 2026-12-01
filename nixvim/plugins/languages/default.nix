{ ... }:

{
  imports = [
    ./markdown.nix
    ./typst.nix
    ./css-modules.nix
    ./arduino.nix
    ./vimtex.nix
  ];

  extraConfigLuaPost = ''
    wk.add {
      { "<leader>l", icon = "󰲒 ", desc = "Language-specific" },
    }
  '';
}
