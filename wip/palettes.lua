-- More themes, a line each: background, foreground, then red, green, yellow, blue, magenta and cyan,
-- usual and bright. wip/ghostty.lua makes the dashboard's colours from them, and strengthens what's
-- too faint. A name of ours after them takes another colour of the same project, where a state
-- would look like another. The values are those of the Ghostty files in
-- https://github.com/mbadolato/iTerm2-Color-Schemes (MIT, at 7694793), and each group names its own
-- project and licence.
-- luacheck: no max line length
return {
  -- Adwaita dark and light, https://github.com/Mofiqul/adwaita.nvim (MIT)
  ["adwaita-dark"] = "1c1c1f ffffff  c01c28 2ec27e f5c211 1e78e4 9841bb 0ab9dc  ed333b 57e389 f8e45c 51a1ff c061cb 4fd2fd",
  ["adwaita-light"] = "ffffff 1d1d20  c01c28 26a269 a2734c 12488b a347ba 2aa1b3  f66151 33d17a e9ad0c 2a7bde c061cb 33c7de",
  -- Ayu, https://github.com/dempfi/ayu (MIT)
  ["ayu-dark"] = "0b0e14 bfbdb6  ea6c73 7fd962 f9af4f 53bdfa cda1fa 90e1c6  f07178 aad94c ffb454 59c2ff d2a6ff 95e6cb",
  ["ayu-light"] = "f8f9fa 5c6166  ea6c6d 6cbf43 eca944 3199e1 9e75c7 46ba94  f07171 86b300 f2ae49 399ee6 a37acc 4cbf99",
  ["ayu-mirage"] = "1f2430 cccac2  ed8274 87d96c facc6e 6dcbfa dabafa 90e1c6  f28779 d5ff80 ffd173 73d0ff dfbfff 95e6cb",
  -- Catppuccin, https://github.com/catppuccin/palette (MIT)
  ["catppuccin-frappe"] = "303446 c6d0f5  e78284 a6d189 e5c890 8caaee f4b8e4 81c8be  eda0a2 b9dba2 ecd7ae adc2f3 f38ed8 98d2ca",
  ["catppuccin-macchiato"] = "24273a cad3f5  ed8796 a6da95 eed49f 8aadf4 f5bde6 8bd5ca  f2a7b2 bde3b0 f4e3c1 adc5f7 f493da a5ded6",
  -- Cobalt2, https://github.com/wesbos/cobalt2-vscode (MIT)
  cobalt2 = "132738 ffffff  ff0000 38de21 ffe50a 1460d2 ff005d 00bbbb  f40e17 3bd01d edc809 5555ff ff55ff 6ae3fa",
  -- Dracula, https://github.com/dracula/dracula-theme (MIT)
  dracula = "282a36 f8f8f2  ff5555 50fa7b f1fa8c bd93f9 ff79c6 8be9fd  ff6e6e 69ff94 ffffa5 d6acff ff92df a4ffff",
  -- Everforest, https://github.com/sainnhe/everforest (MIT)
  ["everforest-dark"] = "232a2e d3c6aa  e67e80 a7c080 dbbc7f 7fbbb3 d699b6 83c092  f85552 8da101 dfa000 3a94c5 df69ba 35a77c",
  ["everforest-dark-hard"] = "1e2326 d3c6aa  e67e80 a7c080 dbbc7f 7fbbb3 d699b6 83c092  f85552 8da101 dfa000 3a94c5 df69ba 35a77c",
  ["everforest-light"] = "efebd4 5c6a72  e67e80 9ab373 c1a266 7fbbb3 d699b6 83c092  f85552 8da101 dfa000 3a94c5 df69ba 35a77c  you=f57d26",
  -- Flexoki, https://github.com/kepano/flexoki (MIT)
  ["flexoki-dark"] = "100f0f cecdc3  d14d41 879a39 d0a215 4385be ce5d97 3aa99f  af3029 66800b ad8301 205ea6 a02f6f 24837b",
  ["flexoki-light"] = "fffcf0 100f0f  af3029 66800b ad8301 205ea6 a02f6f 24837b  d14d41 879a39 d0a215 4385be ce5d97 3aa99f",
  -- GitHub, https://github.com/projekt0n/github-nvim-theme (MIT)
  ["github-dark"] = "0d1117 f0f6fc  ff7b72 3fb950 d29922 58a6ff be8fff 39c5cf  ffa198 56d364 e3b341 79c0ff d2a8ff 56d4dd",
  ["github-dimmed"] = "212830 d1d7e0  f47067 57ab5a c69026 539bf5 b083f0 39c5cf  ff938a 6bc46d daaa3f 6cb6ff dcbdfb 56d4dd",
  ["github-light"] = "ffffff 1f2328  cf222e 116329 4d2d00 0969da 8250df 1b7c83  a40e26 1a7f37 633c01 218bff a475f9 3192aa",
  -- Gruvbox with more contrast, https://github.com/morhetz/gruvbox (MIT)
  ["gruvbox-dark-hard"] = "1d2021 ebdbb2  cc241d 98971a d79921 458588 b16286 689d6a  fb4934 b8bb26 fabd2f 83a598 d3869b 8ec07c",
  ["gruvbox-light-hard"] = "f9f5d7 3c3836  cc241d 98971a d79921 458588 b16286 689d6a  9d0006 79740e b57614 076678 8f3f71 427b58  you=af3a03",
  -- Gruvbox Material, https://github.com/sainnhe/gruvbox-material (MIT)
  ["gruvbox-material-dark"] = "282828 d4be98  ea6962 a9b665 d8a657 7daea3 d3869b 89b482  ea6962 a9b665 d8a657 7daea3 d3869b 89b482",
  ["gruvbox-material-light"] = "fbf1c7 654735  c14a4a 6c782e b47109 45707a 945e80 4c7a5d  c14a4a 6c782e b47109 45707a 945e80 4c7a5d",
  -- Horizon, https://github.com/jolaleye/horizon-theme-vscode (MIT)
  horizon = "1c1e26 d5d8da  e95678 29d398 fab795 26bbd9 ee64ac 59e1e3  ec6a88 3fdaa4 fbc3a7 3fc4de f075b5 6be4e6",
  -- Iceberg, https://github.com/cocopon/iceberg.vim (MIT)
  ["iceberg-dark"] = "161821 c6c8d1  e27878 b4be82 e2a478 84a0c6 a093c7 89b8c2  e98989 c0ca8e e9b189 91acd1 ada0d3 95c4ce",
  ["iceberg-light"] = "e8e9ec 33374c  cc517a 668e3d c57339 2d539e 7759b4 3f83a6  cc3768 598030 b6662d 22478e 6845ad 327698",
  -- Kanagawa, https://github.com/rebelot/kanagawa.nvim (MIT)
  ["kanagawa-dragon"] = "181616 c5c9c5  c4746e 8a9a7b c4b28a 8ba4b0 a292a3 8ea4a2  e46876 87a987 e6c384 7fb4ca 938aa9 7aa89f",
  ["kanagawa-lotus"] = "f2ecbc 545464  c84053 6f894e 77713f 4d699b b35b79 597b75  d7474b 6e915f 836f4a 6693bf 624c83 5e857a  you=cc6d00",
  ["kanagawa-wave"] = "1f1f28 dcd7ba  c34043 76946a c0a36e 7e9cd8 957fb8 6a9589  e82424 98bb6c e6c384 7fb4ca 938aa9 7aa89f",
  -- Melange, https://github.com/savq/melange-nvim (MIT)
  ["melange-dark"] = "292522 ece1d7  bd8183 78997a e49b5d 7f91b2 b380b0 7b9695  d47766 85b695 ebc06d a3a9ce cf9bc2 89b3b6",
  ["melange-light"] = "f1f1f1 54433a  c77b8b 6e9b72 bc5c00 7892bd be79bb 739797  bf0021 3a684a a06d00 465aa4 904180 3d6568",
  -- Monokai, https://github.com/tanvirtin/monokai.nvim (MIT)
  monokai = "272822 fdfff1  f92672 a6e22e e6db74 fd971f ae81ff 66d9ef  f92672 a6e22e e6db74 fd971f ae81ff 66d9ef  work=66d9ef link=ae81ff",
  -- Night Owl, https://github.com/sdras/night-owl-vscode-theme (MIT)
  ["light-owl"] = "ffffff 403f53  d3423e 2aa298 daaa01 4876d6 403f53 08916a  f76e6e 49d0c5 dac26b 5ca7e4 697098 00c990",
  ["night-owl"] = "011627 d6deeb  ef5350 22da6e addb67 82aaff c792ea 21c7a8  ef5350 22da6e ffeb95 82aaff c792ea 7fdbca  you=ffcb8b",
  -- Nightfox, https://github.com/EdenEast/nightfox.nvim (MIT)
  dayfox = "f6f2ee 3d2b5a  a5222f 396847 ac5402 2848a9 6e33ce 287980  b3434e 577f63 b86e28 4863b6 8452d5 488d93",
  duskfox = "232136 e0def4  eb6f92 a3be8c f6c177 569fba c4a7e7 9ccfd8  f083a2 b1d196 f9cb8c 65b1cd ccb1ed a6dae3",
  nightfox = "192330 cdcecf  c94f6d 81b29a dbc074 719cd6 9d79d6 63cdcf  d16983 8ebaa4 e0c989 86abdc baa1e2 7ad5d6",
  -- One, https://github.com/atom/atom (MIT)
  ["one-dark"] = "21252b abb2bf  e06c75 98c379 e5c07b 61afef c678dd 56b6c2  e06c75 98c379 e5c07b 61afef c678dd 56b6c2",
  ["one-light"] = "fafafa 383a42  de3e35 3f953a d2b67c 2f5af3 950095 0184bc  de3e35 3f953a d2b67c 2f5af3 a00095 0184bc",
  -- Poimandres, https://github.com/drcmda/poimandres-theme (MIT)
  poimandres = "1a1e28 a6accd  d0679d 5de4c7 fffac2 89ddff fcc5e9 add7ff  d0679d 5de4c7 fffac2 add7ff fae4fc 89ddff",
  -- Rosé Pine, https://github.com/rose-pine/rose-pine-theme (MIT)
  ["rose-pine"] = "191724 e0def4  eb6f92 31748f f6c177 9ccfd8 c4a7e7 ebbcba  eb6f92 31748f f6c177 9ccfd8 c4a7e7 ebbcba",
  ["rose-pine-dawn"] = "faf4ed 575279  b4637a 286983 ea9d34 56949f 907aa9 d7827e  b4637a 286983 ea9d34 56949f 907aa9 d7827e  work=907aa9 host=d7827e",
  ["rose-pine-moon"] = "232136 e0def4  eb6f92 3e8fb0 f6c177 9ccfd8 c4a7e7 ea9a97  eb6f92 3e8fb0 f6c177 9ccfd8 c4a7e7 ea9a97",
  -- Snazzy, https://github.com/sindresorhus/hyper-snazzy (MIT)
  snazzy = "1e1f29 ebece6  fc4346 50fb7c f0fb8c 49baff fc4cb4 8be9fe  fc4346 50fb7c f0fb8c 49baff fc4cb4 8be9fe",
  -- Solarized, https://github.com/altercation/solarized (MIT)
  ["solarized-dark"] = "002b36 839496  dc322f 859900 b58900 268bd2 d33682 2aa198  cb4b16 586e75 657b83 839496 6c71c4 93a1a1",
  ["solarized-light"] = "fdf6e3 657b83  dc322f 859900 b58900 268bd2 d33682 2aa198  cb4b16 586e75 657b83 839496 6c71c4 93a1a1",
  -- SynthWave '84, https://github.com/robb0wen/synthwave-vscode (MIT)
  synthwave = "000000 dad9c7  f6188f 1ebb2b fdf834 2186ec f85a21 12c3e2  f841a0 25c141 fdf454 2f9ded f97137 19cde6",
  -- Tokyo Night, https://github.com/folke/tokyonight.nvim (Apache-2.0)
  ["tokyo-day"] = "e1e2e7 3760bf  f52a65 587539 8c6c3e 2e7de9 9854f1 007197  ff4774 5c8524 a27629 358aff a463ff 007ea8",
  ["tokyo-moon"] = "222436 c8d3f5  ff757f c3e88d ffc777 82aaff c099ff 86e1fc  ff8d94 c7fb6d ffd8ab 9ab8ff caabff b2ebff",
  ["tokyo-storm"] = "24283b c0caf5  f7768e 9ece6a e0af68 7aa2f7 bb9af7 7dcfff  ff899d 9fe044 faba4a 8db0ff c7a9ff a4daff",
  -- Tomorrow, https://github.com/chriskempson/tomorrow-theme (MIT)
  tomorrow = "ffffff 4d4d4c  c82829 718c00 eab700 4271ae 8959a8 3e999f  c82829 718c00 eab700 4271ae 8959a8 3e999f",
  ["tomorrow-night"] = "1d1f21 c5c8c6  cc6666 b5bd68 f0c674 81a2be b294bb 8abeb7  cc6666 b5bd68 f0c674 81a2be b294bb 8abeb7",
  -- Vesper, https://github.com/raunofreiberg/vesper (MIT)
  vesper = "101010 ffffff  f5a191 90b99f e6b99d aca1cf e29eca ea83a5  ff8080 99ffe4 ffc799 b9aeda ecaad6 f591b2  you=ffc799 bad=ff8080",
}
