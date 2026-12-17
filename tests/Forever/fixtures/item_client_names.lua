-- tests/Forever/fixtures/item_client_names.lua (ROGUE-112): the Forever client's name of each item a setting label names
-- as an {item:id} token, per locale: wago.tools DB2 ItemSparse Display of the Forever client (wowf, build 1.60.1.71139),
-- only these IDs. tests/Forever/helpers/spell_tokens.lua reads it.
return {
    [7676] = {
        enUS = "Thistle Tea",
        deDE = "Disteltee",
        esES = "Té de cardo",
        frFR = "Thé de chardon",
        itIT = "Thistle Tea",
        zhCN = "蓟叶茶",
    },
}
