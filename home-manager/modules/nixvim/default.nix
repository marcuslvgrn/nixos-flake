{
  config,
  lib,
  inputs,
  #  nixosConfig,
  #  userConfig,
  pkgs,
  #  pkgs-stable,
  #  pkgs-unstable,
  hostSettings,
  ...
}:
let
  nixdFlakePath = "${config.home.homeDirectory}/git/nixos-flake";
in
{
  imports = [
    (
      if hostSettings.defaultPkgChannel == "stable" then
        inputs.nixvim.homeModules.nixvim
      else
        inputs.nixvim-unstable.homeModules.nixvim
    )
  ];

  home.packages = with pkgs; [
    ripgrep
  ];

  programs = lib.mkIf config.nixvimEnable {
    nixvim = {
      enable = true;
      vimAlias = true;
      viAlias = true;
      globals.mapleader = " ";

      nixpkgs.source =
        if hostSettings.defaultPkgChannel == "stable" then
          inputs.nixpkgs
        else
          inputs.nixpkgs-unstable;

      opts.termguicolors = true;
      colorschemes.catppuccin.enable = lib.mkDefault true;
      plugins = {
        cmp-buffer.enable = true;
        cmp-path.enable = true;
        cmp_luasnip.enable = true;
        cmp-nvim-lsp.enable = true;
        #      oil.enable = true;
        #      conform_nvim = {
        #        enable = true;
        #        ft = [ "nix" ];
        #        # Tell it to format nix files with nixfmt
        #        formattersByFt = {
        #          nix = [ "nixfmt" ];
        #        };
        #
        #        # Optional: auto-format on save
        #        formatOnSave = {
        #          enable = false;
        #        };
        #      };
        gitsigns = {
          enable = true;
          settings = {
            current_line_blame = true;
            current_line_blame_opts = {
              delay = 0;
              virt_text_opts = "eol";
            };
          };
        };
        "indent-blankline" = {
          enable = true;
          settings = {
            indent = {
              char = " ";
              tab_char = " ";
            };
          };
        };
        lazygit = {
          enable = true;
          settings = {
            floating_window_winblend = 0;
            floating_window_scaling_factor = 0.9;
          };
        };
        lsp = {
          enable = true;
          servers = {
            lua_ls.enable = true;
            nixd = {
              enable = true;
              settings.nixd.options = {
                nixos.expr = ''
                  (builtins.getFlake "${nixdFlakePath}").nixosConfigurations.${hostSettings.hostname}.options
                '';
                home-manager.expr = ''
                  (builtins.getFlake "${nixdFlakePath}").nixosConfigurations.${hostSettings.hostname}.options.home-manager.users.type.getSubOptions []
                '';
              };
            };
          };
        };
        lualine.enable = true;
        luasnip = {
          enable = true;
          fromVscode = [
            {
              paths = "${pkgs.vimPlugins.friendly-snippets}";
            }
          ];
        };
        cmp = {
          enable = true;
          autoLoad = true;

          settings = {
            snippet = {
              expand = "function(args) require('luasnip').lsp_expand(args.body) end";
            };

            completion = {
              autocomplete = [
                "cmp.TriggerEvent.InsertEnter"
                "cmp.TriggerEvent.TextChanged"
              ];
            };

            mapping = {
              "<C-Space>" = "cmp.mapping.complete()";
              "<CR>" = "cmp.mapping.confirm({ select = true })";
            };

            sources = [
              { name = "nvim_lsp"; }
              { name = "luasnip"; } # ← THIS makes snippets appear
              {
                name = "buffer";
                option.keyword_length = 1;
              }
            ];
          };
        };
        telescope = {
          enable = true;
        };
        #      nvim-tree.enable = true;
        neo-tree = {
          enable = true;
          settings = {
            filesystem = {
              filtered_items = {
                visible = true;
              };

              follow_current_file = {
                enabled = true;
              };

              hijack_netrw_behavior = "open_default";
              use_libuv_file_watcher = true;
            };

            buffers = {
              show_unloaded = true; # shows buffers not loaded into memory
              follow_current_file = {
                enabled = true;
              };
            };

            window = {
              position = "left";
              width = 30;
            };
          };
        };
        treesitter.enable = true;
        treesitter.grammarPackages = with pkgs.vimPlugins.nvim-treesitter.builtGrammars; [
          nix
          lua
          bash
          markdown
          vim
          vimdoc
          query
          yaml
          json
        ];
        web-devicons.enable = true;
      };
      extraConfigLua = ''
        vim.api.nvim_create_autocmd("VimEnter", {
          callback = function()
            require("neo-tree.command").execute({
              toggle = true,
              dir = vim.loop.cwd()
            })
          end,
        })
      '';
      extraPlugins = [

      ];
      opts = {
        number = true;
        relativenumber = true;
        cursorline = true;
        shiftwidth = 2;
        tabstop = 2;
        softtabstop = 2;
        expandtab = true;
        autoindent = true;
        smartindent = true;
        guifont = "FiraCodeNerdFontMono-Regular";
      };
      keymaps = [
        {
          mode = "n";
          key = "<leader>g";
          action = ":LazyGit<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>wa";
          action = ":wa<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>w";
          action = ":w<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>q";
          action = ":q<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>ff";
          action = "<cmd>Telescope find_files<CR>";
          options.silent = true;
        }
        {
          mode = "n";
          key = "<leader>fb";
          action = "<cmd>Telescope buffers<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>lg";
          action = "<cmd>Telescope live_grep<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>nt";
          action = "<cmd>Neotree toggle<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>ntb";
          action = "<cmd>Neotree buffers toggle<CR>";
          options.silent = false;
        }
        {
          mode = "n";
          key = "<leader>f";
          action = "<cmd>lua local pos = vim.api.nvim_win_get_cursor(0); vim.cmd('%!nixfmt -'); vim.api.nvim_win_set_cursor(0, pos)<CR>";
          options.desc = "Format current buffer";
        }
        {
          mode = "i";
          key = "<C-x><C-o>";
          action = "<cmd>lua require('cmp').complete()<CR>";
          options.desc = "Open completion menu";
        }
        {
          mode = "i";
          key = "<C-k>";
          action = "<cmd>lua require('luasnip').expand()<CR>";
        }
        {
          mode = [
            "i"
            "s"
          ];
          key = "<C-l>";
          action = "<cmd>lua require('luasnip').jump(1)<CR>";
        }
        {
          mode = [
            "i"
            "s"
          ];
          key = "<C-h>";
          action = "<cmd>lua require('luasnip').jump(-1)<CR>";
        } # {
        #        mode = "i";
        #        key = "<Tab>";
        #        action = "v:lua.require('cmp').visible() and require('cmp').confirm({select = true}) or require('luasnip').expand_or_jumpable() and '<Plug>luasnip-expand-or-jump' or '<Tab>'";
        #        options.expr = true;
        #        options.silent = true;
        #      }
        {
          mode = "s";
          key = "<Tab>";
          action = "<Plug>luasnip-expand-or-jump";
        }
      ];
    };

    #  programs.neovim = {
    #    enable = true;
    #    viAlias = true;
    #    vimAlias = true;
    #    extraLuaConfig = ''
    #      vim.opt.autoindent = true
    #    '';
    #    plugins = with pkgs.vimPlugins; [
    #      nvim-treesitter
    #      nvim-lspconfig
    #    ];
    #  };
  };
}
