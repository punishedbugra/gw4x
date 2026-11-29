-- Cosmetic MW2 death-streak names and artwork used by the class editor.

GW4X = GW4X or {}
GW4X.Loadouts = GW4X.Loadouts or {}

local ROOT = "gw4x_loadout/deathstreaks/"
GW4X.Loadouts.DeathstreakRoster = {
	{
		id = "copycat",
		name = "Copycat",
		namePhrase = "gw4x.loadout.deathstreak.copycat.name",
		description = "Copy the class of the enemy who killed you.",
		descriptionPhrase = "gw4x.loadout.deathstreak.copycat.description",
		unlock = "4 deaths without a kill",
		unlockPhrase = "gw4x.loadout.deathstreak.unlock.4.deaths.without.a.kill",
		icon = ROOT .. "cardicon_copycat.png"
	},
	{
		id = "painkiller",
		name = "Painkiller",
		namePhrase = "gw4x.loadout.deathstreak.painkiller.name",
		description = "Spawn with 3x health for 10 seconds.",
		descriptionPhrase = "gw4x.loadout.deathstreak.painkiller.description",
		unlock = "3 deaths without a kill",
		unlockPhrase = "gw4x.loadout.deathstreak.unlock.3.deaths.without.a.kill",
		icon = ROOT .. "cardicon_painkiller.png"
	},
	{
		id = "martyrdom",
		name = "Martyrdom",
		namePhrase = "gw4x.loadout.deathstreak.martyrdom.name",
		description = "Drop a live grenade just after dying.",
		descriptionPhrase = "gw4x.loadout.deathstreak.martyrdom.description",
		unlock = "4 deaths without a kill",
		unlockPhrase = "gw4x.loadout.deathstreak.unlock.4.deaths.without.a.kill",
		icon = ROOT .. "cardicon_grenadepulldeath.png"
	},
	{
		id = "final_stand",
		name = "Final Stand",
		namePhrase = "gw4x.loadout.deathstreak.final.stand.name",
		description = "Survive a normal death and pull out your pistol.",
		descriptionPhrase = "gw4x.loadout.deathstreak.final.stand.description",
		unlock = "4 deaths without a kill",
		unlockPhrase = "gw4x.loadout.deathstreak.unlock.4.deaths.without.a.kill",
		icon = ROOT .. "cardicon_final_stand.png"
	}
}
