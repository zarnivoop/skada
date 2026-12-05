local _, Skada = ...

-- The old current-vs-previous Compare mode was removed in favor of the
-- two-player inspector. Keep the loadable-module checkbox as the feature
-- switch so users can disable the inspector through Disabled Modules.
Skada:AddLoadableModule("Compare", "Pin two players side by side for ability comparison.", function() end)
