require("neodev").setup({})

-- Setup language servers.
local lspconfig = require('lspconfig')
lspconfig.lua_ls.setup {}
lspconfig.pyright.setup { settings = { python = { analysis = { autoImport = false } } } }
lspconfig.tailwindcss.setup {}
lspconfig.csharp_ls.setup {}
lspconfig.ruff.setup {
    on_attach = function(client, bufnr)
        client.server_capabilities.hoverProvider = false
    end
    ,
    init_options = {
        settings = {
            format = {
                args = { "--preview" }
            },
            lint = {
                args = { "--preview" },
            }
        }
    }
}
lspconfig.ts_ls.setup {
    init_options = {
        plugins = {
            {
                name = "@vue/typescript-plugin",
                location = "/Users/prose/.nvm/versions/node/v24.11.1/lib/node_modules/@vue/language-server",
                languages = { "vue" },
            },
        },
    },
    filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact", "vue" },
}
lspconfig.volar.setup{}
lspconfig.rust_analyzer.setup {
    -- Server-specific settings. See `:help lspconfig-setup`
    settings = {
        ['rust-analyzer'] = {},
    },
}
