{ config, pkgs, osConfig, ... }:
let
  inherit (osConfig.my) configPath;
in
{
  # Link the live checkout when there is one, so plugin updates stay editable.
  xdg.configFile."nvim".source =
    if configPath != null
    then config.lib.file.mkOutOfStoreSymlink "${configPath}/modules/home/shell/neovim/nvim"
    else ./nvim;

  # clangd 在没有 compile_commands.json 时默认调用 `clang`；按文件后缀拆分 C++ 与 C，
  # 避免给 .c 文件注入 -std=c++23 / g++，同时保证 libstdc++ / bits/stdc++.h 正常解析。
  xdg.configFile."clangd/config.yaml" = {
    force = true;
    text = ''
      If:
        PathMatch: [.*\.cc$, .*\.cpp$, .*\.cxx$, .*\.hpp$, .*\.hh$, .*\.hxx$]
      CompileFlags:
        Compiler: g++
        Add: [-std=c++23]
      ---
      If:
        PathMatch: [.*\.c$]
      CompileFlags:
        Compiler: gcc
    '';
  };

  programs.neovim = {
    enable = true;
    # Keep the live ./nvim directory; load Home Manager's init code via the wrapper.
    sideloadInitLua = true;
    withNodeJs = false;
    withPython3 = false;
    withRuby = false;
    # Only on Neovim's PATH: nvim-treesitter (main) builds parsers with the
    # tree-sitter CLI and a C compiler; Mason installs npm-based servers; the
    # <F5> keymap compiles C++ with g++; clangd/clang-format come from
    # clang-tools. Make sure clangd is not installed by Mason.
    extraPackages = [
      pkgs.tree-sitter
      pkgs.gcc
      pkgs.nodejs
      pkgs.clang-tools
    ];
  };
}
