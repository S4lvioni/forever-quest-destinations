local _, FQD = "ForeverQuestDestinations", {locales={enUS={}}}
assert(loadfile("ForeverQuestDestinations/Core.lua"))("ForeverQuestDestinations", FQD)

ForeverQuestDestinationsDB = {questFilter="completed"}
FQD:InitializeSettings()
assert(ForeverQuestDestinationsDB.questFilter == "completed", "valid filter must persist")
assert(ForeverQuestDestinationsDB.currentContinentOnly == false, "continent filter defaults off")

ForeverQuestDestinationsDB.questFilter = "pending"
ForeverQuestDestinationsDB.currentContinentOnly = true
FQD:InitializeSettings()
assert(ForeverQuestDestinationsDB.questFilter == "pending", "pending filter must persist")
assert(ForeverQuestDestinationsDB.currentContinentOnly == true, "continent filter must persist")

ForeverQuestDestinationsDB.questFilter = "invalid"
FQD:InitializeSettings()
assert(ForeverQuestDestinationsDB.questFilter == "all", "invalid filter must fall back to all")

print("quest filter settings tests: OK")
