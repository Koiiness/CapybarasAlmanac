-- Developer build marker. This file is in the repository (and in installs
-- made from it, like the owner's), but the Beta, CurseForge and guild zips
-- leave it out, which turns off the testing tools: /ca tour, /ca shots,
-- /ca testcard, /ca talentdebug, /ca perf, /ca debug, and the diagnostics
-- saved for checking the addon (ns.db.diag).
local _, ns = ...
ns.dev = true
