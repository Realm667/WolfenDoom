/*
 * Copyright (c) 2021 AFADoomer
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all
 * copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 * SOFTWARE.
**/

class DamageInfo
{
	PlayerInfo player;
	Actor attacker;
	String infoname;
	Vector3 attackerpos;
	int distance;
	int angle;
	int damage;
	int timeout;
	double alpha;
	Color clr;
}

class DamageTracker : EventHandler
{
	Array<DamageInfo> events;
	Color blend[players.Size()];
	Color oldblend[players.Size()];
	int lasttick;
	AchievementTracker achievements;

	override void WorldThingDamaged(WorldEvent e)
	{
		let player = e.thing.player;

		if (!player) { return; }

		if (player.mo)
		{
			Actor attacker = null;
			String infoname = "";
			Color flashclr = player.mo.GetPainFlash();

			if (flashclr.a != 0) { return; }

			// If the attacker is still alive (and not the player), use their data
			if (player.attacker)
			{
				if (player.attacker == player.mo)
				{
					infoname = "Player " .. player.mo.PlayerNumber();
				}
				else { attacker = player.attacker; }
			}
			else // Otherwise, treat it as world-induced damage
			{
				infoname = "World";
			}

			DamageInfo info;

			// Save information about a new attacker if it isn't already being tracked
			int attackerindex = FindAttacker(player, attacker, infoname);
			if (attackerindex == events.Size())
			{
				info = New("DamageInfo");
				info.attacker = attacker;
				info.infoname = infoname;
				info.player = player;
				info.alpha = 0.0;

				events.Push(info);
			}
			else { info = events[attackerindex]; }

			// And save additional information
			if (info)
			{
				info.clr = flashclr;

				if (attacker)
				{
					info.attackerpos = attacker.pos;
					info.angle = int(360 - player.mo.deltaangle(player.mo.angle, player.mo.AngleTo(attacker)));
				}
				else  // If no attacker actor, assume it was something behind the player's current movement direction that caused the damage (e.g., explosion)
				{
					info.attackerpos = player.mo.pos - player.mo.vel;
					info.angle = int(360 - player.mo.deltaangle(player.mo.angle, atan2(-player.mo.vel.y, -player.mo.vel.x)));
				}
				info.distance = clamp(int(56 - level.Vec3Diff(player.mo.pos, info.attackerpos).length() / 64), 0, 64);
				info.damage = min(info.damage + e.damage * 4, 140);
				info.timeout = level.time + info.damage;
			}

			if (achievements) { achievements.damaged[player.mo.PlayerNumber()] = true; }
		}
	}

	override void WorldTick()
	{
		if (!achievements) { achievements = AchievementTracker.ActiveTracker(); }

		for (int i = 0; i < events.Size(); i++)
		{
			if (events[i].damage > 0) { events[i].damage--; }

			if (events[i].timeout < level.time) { events.Delete(i); }
			else if (events[i].timeout < level.time + 35) { events[i].alpha = (events[i].timeout - level.time) / 35.0; }
			else if (events[i].alpha < 1.0) { events[i].alpha = min(1.0, events[i].alpha + 0.1); }
			else { events[i].alpha = 1.0; }
		}

		lasttick = level.time;
	}

	int FindAttacker(PlayerInfo player, Actor attacker, String infoname = "")
	{
		for (int i = 0; i < events.Size(); i++)
		{
			if (events[i].player != player) { continue; }

			if (attacker && events[i].attacker == attacker) { return i; }
			else if (infoname.length() && events[i].infoname ~== infoname) { return i; }
		}

		return events.Size();
	}

	// Lifted from https://github.com/coelckers/gzdoom/blob/4bcea0ab783c667940008a5cab6910b7a826f08c/src/rendering/2d/v_blend.cpp#L59
	static const uint DamageToAlpha[] =
	{
		0,   8,  16,  23,  30,  36,  42,  47,  53,  58,  62,  67,  71,  75,  79,
		83,  87,  90,  94,  97, 100, 103, 107, 109, 112, 115, 118, 120, 123, 125,
		128, 130, 133, 135, 137, 139, 141, 143, 145, 147, 149, 151, 153, 155, 157,
		159, 160, 162, 164, 165, 167, 169, 170, 172, 173, 175, 176, 178, 179, 181,
		182, 183, 185, 186, 187, 189, 190, 191, 192, 194, 195, 196, 197, 198, 200,
		201, 202, 203, 204, 205, 206, 207, 209, 210, 211, 212, 213, 214, 215, 216,
		217, 218, 219, 220, 221, 221, 222, 223, 224, 225, 226, 227, 228, 229, 229,
		230, 231, 232, 233, 234, 235, 235, 236, 237
	};

	static Color, double, int GetDamageBlend(PlayerInfo player)
	{
		DamageTracker damagehandler = DamageTracker(EventHandler.Find("DamageTracker"));

		if (!damagehandler) { return 0x0, 0.0, 1; }

		String temp;
		int pnum = player.mo.PlayerNumber();
		Color clr = damagehandler.blend[pnum];

		int damageamount = 0;
		for (int i = 0; i < damagehandler.events.Size(); i++)
		{
			if (damagehandler.events[i].player == player)
			{
				damageamount += damagehandler.GetAmount(i);
			}
		}

		if (!damageamount)
		{
			damagehandler.blend[pnum] = 0x0;
			damagehandler.oldblend[pnum] = 0x0;
			return 0x0, 0.0, 1; // If no damage found, return early
		}

		damagehandler.oldblend[pnum] = damagehandler.blend[pnum];

		double blendalpha = clamp((DamageTracker.DamageToAlpha[clamp(damageamount, 0, 113)] / 255.0) * blood_fade_scalar * 1.25, 0.0, 1.0);

		for (int i = 0; i < damagehandler.events.Size(); i++)
		{
			if (damagehandler.events[i].player == player)
			{
				let d = damagehandler.events[i];

				double percentage = damagehandler.GetAmount(i) * 1.0 / damageamount;
				clr = damagehandler.AddBlend(clr, d.clr, percentage);

				if (boa_debugscreenblends)
				{
					String attackername = "World/Player";
					if (d.attacker) { attackername = d.attacker.getclassname(); }
					if (temp.length()) { temp = temp .. ",\n"; }
					temp = temp .. string.format("> Damage from %s: %x (%.2f) => %x", attackername, d.clr, percentage, clr);
				}
			}
		}

		damagehandler.blend[pnum] = clr;
		if (!clr) { blendalpha = 0.0; }

		if (boa_debugscreenblends) { console.printF("%s\nFinal blend: %x at %.2f", temp, damagehandler.blend[pnum], blendalpha); }

		return damagehandler.blend[pnum], blendalpha, max(1, damageamount);
	}

	// See V_AddBlend in v_blend.cpp
	static Color AddBlend (Color base, Color add, double alpha)
	{
		if (alpha <= 0) { return base; }

		double a2 = base.a + (1 - base.a) * alpha;
		double a3 = base.a / a2;

		int r = int(base.r * a3 + add.r * (1 - a3));
		int g = int(base.g * a3 + add.g * (1 - a3));
		int b = int(base.b * a3 + add.b * (1 - a3));

		return r * 0x10000 + g * 0x100 + b;
	}

	int GetAmount(int i)
	{
		if (events[i] && events[i].timeout) { return max(0, events[i].timeout - level.time); }

		return 0;
	}
}

class ThingTracker : EventHandler
{
	Array<Actor> grenades;

	override void WorldThingSpawned(WorldEvent e)
	{
		let grenade = GrenadeBase(e.thing);
		if (grenade)
		{
			grenades.Push(grenade);
			return;
		}
	}

	override void WorldThingDestroyed(WorldEvent e)
	{
		let grenade = GrenadeBase(e.thing);

		if (!grenade) { return; }

		int g = grenades.Find(grenade);
		grenades.Delete(g);
	}

	static Actor LookForGrenades(Actor mo)
	{
		if (mo.bBoss) { return null; }

		ThingTracker tracker = ThingTracker(EventHandler.Find("ThingTracker"));
		if (!tracker) { return null; }

		Actor closest = null;

		for (int g = 0; g < tracker.grenades.Size(); g++)
		{
			let grenade = tracker.grenades[g];

			int feardistance = int(grenade.radius + (GrenadeBase(grenade) ? GrenadeBase(grenade).feardistance : mo.radius * 2));

			if (!mo.CheckSight(grenade)) { continue; }
			if (grenade.bMissile && (grenade.target == mo || (grenade.target is "PlayerPawn" && Actor.absangle(grenade.angle + 180, mo.AngleTo(grenade.target)) > 30))) { continue; } // Ignore missiles fired from self and any from a player that aren't aimed at you
			if (mo.Distance3d(grenade) > (grenade.bMissile ? feardistance * max(grenade.Speed, grenade.vel.length()) : feardistance)) { continue; }
			if (grenade.pos.z > mo.pos.z + mo.height || grenade.pos.z + grenade.height < mo.pos.z) { continue; }
			if (closest && mo.Distance3d(grenade) > mo.Distance3d(closest)) { continue; }

			closest = grenade;
		}

		return closest;
	}
}

class InventoryTracker : EventHandler
{
	InventoryHolder[MAXPLAYERS] inventories;

	static void Save(Actor mo)
	{
		int pnum = mo.PlayerNumber();
		if (pnum < 0) { return; }

		InventoryTracker tracker = InventoryTracker(EventHandler.Find("InventoryTracker"));
		if (!tracker) { return; }

		tracker.inventories[pnum] = New("InventoryHolder");
		tracker.inventories[pnum].owner = mo;
		tracker.inventories[pnum].HoldInventory(mo.Inv);
	}

	static void Restore(Actor mo)
	{
		int pnum = mo.PlayerNumber();
		if (pnum < 0) { return; }

		InventoryTracker tracker = InventoryTracker(EventHandler.Find("InventoryTracker"));
		if (!tracker) { return; }

		tracker.inventories[pnum].RestoreInventory(mo);
		tracker.inventories[pnum].Destroy();
	}

	static void Clear(Actor mo)
	{
		int pnum = mo.PlayerNumber();
		if (pnum < 0) { return; }

		InventoryTracker tracker = InventoryTracker(EventHandler.Find("InventoryTracker"));
		if (!tracker) { return; }

		tracker.inventories[pnum].Destroy();
	}
}

class Achievement
{
	String icon;
	String title;
	bool complete[MAXPLAYERS];
	int value[MAXPLAYERS];
	Vector2 pos;
	Vector2 size, fullsize;
}

class AchievementTracker : StaticEventHandler
{
	// Use the game mode, not the number of connected players.
	static AchievementTracker ActiveTracker()
	{
		if (multiplayer) return null;
		return AchievementTracker(StaticEventHandler.Find("AchievementTracker"));
	}

	transient CVar recordvar[4];
	int record;
	Array<Achievement> records;
	bool allowed;
	const cheats_allowed = 1;
	int time[MAXPLAYERS];
	bool profileLoaded[MAXPLAYERS];
	transient ui int lastTimeSent;

	int pistolshots[MAXPLAYERS];
	int knifekills[MAXPLAYERS];
	int levelstats[MAXPLAYERS][3];
	int damaged[MAXPLAYERS];
	int reloads[MAXPLAYERS];
	int manualreloads[MAXPLAYERS];
	int surrenders[MAXPLAYERS];
	int grenades[MAXPLAYERS];
	int totalgrenades[MAXPLAYERS];
	int exhaustion[MAXPLAYERS];
	int lastminedeath[MAXPLAYERS];
	int minedeaths[MAXPLAYERS];
	int shots[MAXPLAYERS][2];
	int zombies[MAXPLAYERS];
	bool weapons[MAXPLAYERS][16];
	int fieldkits[MAXPLAYERS];
	int chests[MAXPLAYERS];
	int deadwounded[MAXPLAYERS];
	int gibs[MAXPLAYERS];
	int coins[MAXPLAYERS];
	int keycount;
	int shovelkills[MAXPLAYERS];

	static const Class<Weapon> weaponlist[] = {
		"KnifeSilent",
		"Shovel",
		"Firebrand",
		"Luger9mm",
		"Walther9mm",
		"TrenchShotgun",
		"Browning5",
		"MP40",
		"Sten",
		"Kar98k",
		"G43",
		"Pyrolight",
		"Nebelwerfer",
		"Panzerschreck",
		"TeslaCannon",
		"UMG43"
	};

	enum Achievements
	{
		ACH_GUNSLINGER = 0,	// Fire 1000 pistol shots (total across all levels)
		ACH_PERFECTIONIST,	// Finish a map with 100% kills/treasure/secrets
		ACH_SPEEDRUNNER,	// Finish a map in under half the par time
		ACH_TRICKSTER,		// Finish a map while leaving at least one key behind
		ACH_IMPENETRABLE,	// Finish a map without taking damage
		ACH_DISGRACE = 5,	// Finish off a boss enemy with kicks
		ACH_PACIFIST,		// Finish a map without killing any enemies
		ACH_CLEARSHOT,		// Use the Kar98k to snipe an enemy over 6000 units away
		ACH_WATCHYOURSTEP,	// Kill 3 Nazis with a single placed mine
		ACH_CHEVALIER,		// Kill a loper with only the primary fire of the Firebrand
		ACH_1915 = 10,		// Complete C3M4 with no gas mask
		ACH_ASSASSIN,		// Stealth kill 10 enemies (total across all levels)
		ACH_NAUGHTY,		// Use the 'give', 'noclip', or 'god' cheat
		ACH_MINRELOADS,		// Fewer than 25 weapon reloads in a map
		ACH_NORELOADS,		// Complete a map without manually reloading
		ACH_SURRENDERS = 15,// Cause 5 enemies to surrender (total across all levels)
		ACH_NOGRENADES,		// Complete a map without using grenades
		ACH_BOOM,			// Use 40 grenades (total across all levels)
		ACH_SPAM,			// Manually save 100 times (total across all levels)
		ACH_SPRINT,			// Exhaust stamina 50 times (total across all levels)
		ACH_LIQUIDDEATH = 20, // Die from lava, drowning, and mutant poison pools
		ACH_PESTS,			// Die to spiders, bats, or rats
		ACH_ACCURACY,		// 75% accuracy or higher when over 100 player bullet tracers have been fired (total across all levels)
		ACH_ZOMBIES,		// Kill 500 zombies (total across all levels)
		ACH_IRONMAN,		// Collect all Eisenmann files (across all levels)
		ACH_BEAMMEUP = 25,	// Collect all Mayan artifacts (across all levels)
		ACH_FULLARSENAL,	// Collect all (non-Astrostein or Keen) weapons at least once (across all levels)
		ACH_COMBATMEDIC,	// Use 20 field kits (total across all levels)
		ACH_TREASUREHUNTER,	// Open 20 supply chests (total across all levels)
		ACH_GOLDDIGGER,		// Pick up 1000 gold (total across all levels)
		ACH_STAYDEAD = 30,	// Kill 50 wounded enemies (total across all levels)
		ACH_GIBEMALL,		// Gib 100 Nazis (total across all levels)
		ACH_NEAT,			// Collect all 3 Keen cartridges (total across all levels)
		ACH_ADDICTED,		// Play BoA for more than 10 hours (total across all levels)
		ACH_TROPHYHUNTER,	// Collect all four award trophies
		ACH_SHOVEL = 35,	// Kill 100 enemies with the shovel

		ACH_LASTACHIEVEMENT, // Marker index for the end of the list of regular achievements

		// These are tracked internally but not reported as achievements
		// They are transferred to the CVars, so are carried across games
		//  These are bits/flags of the current objective status
		STAT_CARTRIDGES = 55, // Bit list of Keen cartridges
		STAT_LIQUIDDEATH,	// Bit list of water/lava/poison death status
		STAT_AWARDS,		// Bit list of awards
		//  These just store raw integer counts
		STAT_SAVES,			// Save the number of saves across all games
		STAT_PLAYTIME,		// Save the total play time value across games
	};

	override void OnRegister()
	{
		recordvar[0] = CVar.FindCVar("boa_achievementrecord0");
		recordvar[1] = CVar.FindCVar("boa_achievementrecord1");
		recordvar[2] = CVar.FindCVar("boa_achievementrecord2");
		recordvar[3] = CVar.FindCVar("boa_achievementrecord3");

		for (int a = 0; a < 60; a++)
		{
			Achievement ach = New("Achievement");
			if (ach)
			{
				if (a < ACH_LASTACHIEVEMENT)
				{
					ach.icon = String.Format("ACHVMT%02i", a);
					ach.title = String.Format("ACHIEVEMENT%i", a);
				}
				ach.complete[consoleplayer] = false;
				records.Push(ach);
			}
		}

	}

	void LoadProfile(int pnum)
	{
		if (multiplayer) return;
		if (pnum < 0 || pnum >= MAXPLAYERS) { return; }
		if (profileLoaded[pnum]) { return; }
		profileLoaded[pnum] = true;
		for (int i = 0; i < recordvar.Size(); i++)
		{
			let profile = CVar.GetCVar(Name(String.Format("boa_achievementrecord%d", i)), players[pnum]);
			String value = profile ? profile.GetString() : "";

			if (value.length())
			{
				Array<String> parse;
				value = Decode(value, 7);
				value.Split(parse, "|");

				for (int a = 0; a < min(15, parse.Size()); a++)
				{
					int index = i * 15 + a;

					switch (index)
					{
						case STAT_PLAYTIME:
							records[STAT_PLAYTIME].complete[pnum] = true;
							records[STAT_PLAYTIME].value[pnum] = parse[a].ToInt();
							break;
						case STAT_SAVES:
							records[STAT_SAVES].complete[pnum] = true;
							records[STAT_SAVES].value[pnum] = parse[a].ToInt();
							break;
						case STAT_LIQUIDDEATH:
							records[STAT_LIQUIDDEATH].complete[pnum] = true;
							records[STAT_LIQUIDDEATH].value[pnum] = parse[a].ToInt();
							break;
						case STAT_AWARDS:
							records[STAT_AWARDS].complete[pnum] = true;
							records[STAT_AWARDS].value[pnum] = parse[a].ToInt();
							break;
						case STAT_CARTRIDGES:
							records[STAT_CARTRIDGES].complete[pnum] = true;
							records[STAT_CARTRIDGES].value[pnum] = parse[a].ToInt();
							break;
						default:
							Achievement ach = records[index];
							if (ach)
							{
								ach.value[pnum] = parse[a].ToInt();
								if (ach.value[pnum] > 1 << 16) { ach.complete[pnum] = true; } // Allow 16 bits for data
							}
							break;
					}
				}
			}
		}
	}

	override void WorldTick()
	{
		if (multiplayer) return;
		for (int p = 0; p < MAXPLAYERS; p++)
		{
			if (!playeringame[p] || !players[p].mo) { continue; }
			LoadProfile(p);
			CheckStats(p);
			if (shots[p][1] > 100 && shots[p][0] * 100.0 / shots[p][1] > 75) { CheckAchievement(p, ACH_ACCURACY); }
			if (players[p].cmd.buttons & BT_RELOAD) { manualreloads[p]++; }
			if (gameaction == ga_savegame) { CheckAchievement(p, ACH_SPAM); }
			if (level.time % 35 == 0) { CheckAchievement(p, ACH_ADDICTED); }
			let debug = CVar.GetCVar("boa_debugachievements", players[p]);
			if ((!debug || !debug.GetInt()) && (players[p].cheats & (CF_NOCLIP | CF_NOCLIP2 | CF_GODMODE | CF_GODMODE2 | CF_BUDDHA | CF_BUDDHA2))) { CheckAchievement(p, ACH_NAUGHTY); }
		}
	}

	override void WorldUnloaded(WorldEvent e)
	{
		if (multiplayer) return;
		SaveStatsToPersistent();
	}

	override void WorldLoaded(WorldEvent e)
	{
		if (multiplayer) return;
		if (e.IsSaveGame) { GetStatsFromPersistent(); } // Only restore from saved values if a save game was loaded

		// Achievements only work on CxMy and TEST_x named maps
		if ((level.mapname.Left(1) ~== "C" && level.mapname.Mid(2, 1) ~== "M") || (level.mapname.Left(5) ~== "TEST_")) { allowed = true; }
		else { allowed = false; }
	}

	override void WorldThingSpawned(WorldEvent e)
	{
		if (multiplayer) return;
		if (e.Thing is "PlayerTracer" && PlayerTracer(e.Thing).target && PlayerTracer(e.Thing).target.player)
		{
			int pnum = PlayerTracer(e.Thing).target.PlayerNumber();
			if (e.Thing is "LugerTracer") { CheckAchievement(pnum, ACH_GUNSLINGER); }
		}
		else if (e.Thing is "KeyBase") { keycount++; }
	}

	override void WorldThingDied(WorldEvent e)
	{
		if (multiplayer) return;
		if (e.Thing is "ZombieStandard" && e.Thing.target && e.Thing.target.player) { CheckAchievement(e.Thing.target.PlayerNumber(), ACH_ZOMBIES); }
	}

	override void WorldLinePreActivated(WorldEvent e)
	{
		if (multiplayer) return;
		let line = e.activatedline;

		CheckSpecials(line.special);
	}

	override void NetworkProcess(ConsoleEvent e)
	{
		if (multiplayer) return;
		if (e.Player < 0 || e.Player >= MAXPLAYERS || !playeringame[e.Player]) { return; }
		LoadProfile(e.Player);
		if (e.Name == "achievement" && e.args[0] > -1 && e.args[0] < 60)
		{
			if (e.args[0] > ACH_LASTACHIEVEMENT)
			{
				records[e.args[0]].value[e.Player] = e.args[1] ? e.args[1] : 0;
				SaveEncoded(3, e.Player);
			}
			else
			{
				if (e.args[1]) { UpdateRecord(e.Player, e.args[0], e.args[1] > 0, false, true); }
				else { UpdateRecord(e.Player, e.args[0], true, false, true); }
			}
		}
		else if (e.Name == "printachievements" && e.Player == consoleplayer)
		{
			for (int a = 0; a < ACH_LASTACHIEVEMENT; a++)
			{
				String title = ZScriptTools.StripColorCodes(StringTable.Localize(records[a].title, false));
				title.Replace(String.Format("%c", 0x0A), "\cC - ");

				if (a < records.Size() && records[a].complete[e.Player]) { title = "\cJ" .. title .. " (" .. SystemTime.Format("%d %b %Y, %T", records[a].value[e.Player]) .. ")"; }
				else { title = "\cR" .. title; }

				console.printf(title);
			}

			console.printf("Number of saves: %i", records[STAT_SAVES].value[e.Player]);

			int sec = records[STAT_PLAYTIME].value[e.Player];
			console.printf("Total play time: \cF%02d:%02d:%02d", sec / 3600, (sec % 3600) / 60, sec % 60);

			console.printf("Flag fields:\n  Cartridges: %i\n  Liquid Deaths: %i\n  Trophies: %i", records[STAT_CARTRIDGES].value[e.Player], records[STAT_LIQUIDDEATH].value[e.Player], records[STAT_AWARDS].value[e.Player]);
		}
		else if (e.Name == "clearachievements")
		{
			// Reset all variables, up to play time...  Intentionally don't reset play time.
			for (int a = 0; a < 59; a++)
			{
				records[a].complete[e.Player] = false;
				records[a].value[e.Player] = 0;
			}

			// Make sure the CVars are updated also.
			for (int c = 0; c < 4; c++) { SaveEncoded(c, e.Player); }
		}
		else if (!e.IsManual && e.Name == "time") { time[e.Player] = e.args[0]; }
	}

	void CheckStats(int pnum)
	{
		if (
			levelstats[pnum][0] != players[pnum].killcount ||
			levelstats[pnum][1] != players[pnum].itemcount ||
			levelstats[pnum][2] != players[pnum].secretcount
		)
		{
			levelstats[pnum][0] = players[pnum].killcount;
			levelstats[pnum][1] = players[pnum].itemcount;
			levelstats[pnum][2] = players[pnum].secretcount;

			CheckAchievement(pnum, ACH_PERFECTIONIST);
		}
	}

	// Check for achievements on level exit
	static void CheckSpecials(int special = -1)
	{
		if (multiplayer) return;
		if (
			special == -1 || // Force checking regardless of special if none was passed
			special == 243 || // Exit_Normal
			special == 244 || // Exit_Secret
			special == 74 // Teleport_NewMap
		)
		{
			for (int p = 0; p < MAXPLAYERS; p++)
			{
				if (!playeringame[p] || !players[p].mo) { continue; }
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_SPEEDRUNNER);
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_IMPENETRABLE);
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_TRICKSTER);
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_PACIFIST);
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_1915);
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_MINRELOADS);
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_NORELOADS);
				AchievementTracker.CheckAchievement(p, AchievementTracker.ACH_NOGRENADES);
			}
		}
	}

	static void CheckAchievement(int pnum, int a)
	{
		if (pnum < 0 || pnum >= MAXPLAYERS || !playeringame[pnum] || a < 0 || a >= ACH_LASTACHIEVEMENT) { return; }

		AchievementTracker achievements = AchievementTracker.ActiveTracker();
		if (
			!achievements ||
			(
				!achievements.allowed &&
				// Allow these achievements on any map, including INTERMAP
				a != AchievementTracker.ACH_ADDICTED &&
				a != AchievementTracker.ACH_TREASUREHUNTER &&
				a != AchievementTracker.ACH_GOLDDIGGER &&
				// These are only attainable in INTERMAP
				a != AchievementTracker.ACH_IRONMAN &&
				a != AchievementTracker.ACH_BEAMMEUP
			)
		)
		{
			return;
		}

		achievements.LoadProfile(pnum);
		achievements.DoChecks(pnum, a);
	}

	static int IsComplete(int a)
	{
		AchievementTracker achievements = AchievementTracker.ActiveTracker();
		if (!achievements) { return false; }

		if (a >= achievements.records.Size()) { return false; }

		return achievements.records[a].value[consoleplayer];
	}

	void DoChecks(int pnum, int a)
	{
		if (a < records.Size())
		{
			if (a == ACH_NAUGHTY) // Always apply this countermeasure, regardless of if the achievement was already awarded
			{
				// Reset session-based, achievements if you use 'give', 'god', 'noclip', or 'buddha' cheats
				// This does not reset achievements that have already been accomplished, nor does it reset
				// play time, savegame count, Keen cartridge status, or Trophy status
				if (!records[ACH_GUNSLINGER].complete[pnum]) { records[ACH_GUNSLINGER].value[pnum] = pistolshots[pnum] = 0; }
				if (!records[ACH_ASSASSIN].complete[pnum]) { records[ACH_ASSASSIN].value[pnum] = knifekills[pnum] = 0; }
				if (!records[ACH_SURRENDERS].complete[pnum]) { records[ACH_SURRENDERS].value[pnum] = surrenders[pnum] = 0; }
				if (!records[ACH_BOOM].complete[pnum]) { records[ACH_BOOM].value[pnum] = totalgrenades[pnum] = 0; }
				if (!records[ACH_SPRINT].complete[pnum]) { records[ACH_SPRINT].value[pnum] = exhaustion[pnum] = 0; }
				if (!records[ACH_ZOMBIES].complete[pnum]) { records[ACH_ZOMBIES].value[pnum] = zombies[pnum] = 0; }

				if (!records[ACH_FULLARSENAL].complete[pnum])
				{
					for (int w = 0; w < 16; w++) { weapons[pnum][w] = false; }
				}

				if (!records[ACH_COMBATMEDIC].complete[pnum]) { records[ACH_COMBATMEDIC].value[pnum] = fieldkits[pnum] = 0; }
				if (!records[ACH_TREASUREHUNTER].complete[pnum]) { records[ACH_TREASUREHUNTER].value[pnum] = chests[pnum] = 0; }
				if (!records[ACH_GOLDDIGGER].complete[pnum]) { records[ACH_GOLDDIGGER].value[pnum] = coins[pnum] = 0; }
				if (!records[ACH_STAYDEAD].complete[pnum]) { records[ACH_STAYDEAD].value[pnum] = deadwounded[pnum] = 0; }
				if (!records[ACH_GIBEMALL].complete[pnum]) { records[ACH_GIBEMALL].value[pnum] = gibs[pnum] = 0; }

				UpdateRecord(pnum, a, true, records[a].complete[pnum], true);

				if (self && !cheats_allowed) { self.Destroy(); } //a new handler will open on next level

				return;
			}
		}

		bool complete = false;
		bool silent = false;
		bool pass = true;

		switch (a)
		{
			case ACH_GUNSLINGER:  // Checked here in WorldThingSpawned function
				if (++pistolshots[pnum] >= 1000) { complete = true; }
				break;
			case ACH_PERFECTIONIST: // Checked here in CheckSpecials function
				if (
					players[pnum].killcount == level.total_monsters &&
					players[pnum].itemcount == level.total_items &&
					players[pnum].secretcount == level.total_secrets
				)
				{
					complete = true;
				}
				break;
			case ACH_SPEEDRUNNER:
				if (level.partime && (level.maptime / 35) < level.partime / 2) { complete = true; }
				break;
			case ACH_TRICKSTER:
				if (!keycount) { break; }

				ThinkerIterator keys = ThinkerIterator.Create("KeyBase", Thinker.STAT_DEFAULT);
				Actor key;

				while (key = Actor(keys.Next()))
				{
					if (!key.bDormant)
					{
						complete = true;
						break;
					}
				}

				break;
			case ACH_IMPENETRABLE:  // Checked here in CheckSpecials function
				if (!damaged[pnum]) { complete = true; }
				break;
			case ACH_PACIFIST:
				// Single-player killcount includes kills made by other monsters.
				let mapStats = PersistentAchievementTracker(EventHandler.Find("PersistentAchievementTracker"));
				complete = players[pnum].killcount == (mapStats ? mapStats.infightingKills : 0);
				break;
			case ACH_WATCHYOURSTEP: // Set up in the Nazi class's Die function
				if (lastminedeath[pnum] == 0 || lastminedeath[pnum] > level.time - 5)
				{
					if (++minedeaths[pnum] >= 3) { complete = true; }
				}
				else { minedeaths[pnum] = 1; }
				lastminedeath[pnum] = level.time;
				break;
			case ACH_1915: // Checked here in CheckSpecials function
				if (level.mapname == "C3M4" && !players[pnum].mo.FindInventory("ZyklonMask")) { complete = true; }
				break;
			case ACH_ASSASSIN: // Set up in the Nazi class's DamageMobj function
				if (++knifekills[pnum] >= 10) { complete = true; }
				break;
			case ACH_MINRELOADS: // Total reloads incremented in NaziWeapon class A_Reloading function
				if (reloads[pnum] <= 25) { complete = true; }
				break;
			case ACH_NORELOADS: // Manual reloads incremented here in WorldTick function
				if (!manualreloads[pnum]) { complete = true; }
				break;
			case ACH_SURRENDERS: // Checked in Nazi class DoSurrender function
				if (++surrenders[pnum] >= 5) { complete = true; }
				break;
			case ACH_NOGRENADES: // Checked in HandGrenade PostBeginPlay
				if (!grenades[pnum]) { complete = true; }
				break;
			case ACH_BOOM: // Checked in HandGrenade PostBeginPlay
				if (++totalgrenades[pnum] >= 40) { complete = true; }
				break;
			case ACH_SPAM: // Checked here in WorldTick function
				if (++records[STAT_SAVES].value[pnum] >= 100) { complete = true; }
				SaveEncoded(3, pnum);
				break;
			case ACH_SPRINT: // Checked from BoASprinting powerup
				if (++exhaustion[pnum] >= 50) { complete = true; }
				break;
			case ACH_LIQUIDDEATH:
				if (records[STAT_LIQUIDDEATH].value[pnum] == 7) { complete = true; }
				SaveEncoded(3, pnum);
				break;
			case ACH_ZOMBIES: // Set up in the Nazi Die function
				if (++zombies[pnum] >= 500) { complete = true; }
				break;
			case ACH_FULLARSENAL: // Set up in the NaziWeapon class
				if (records[ACH_NAUGHTY].value[pnum] == time[pnum]) { break; }

				for (int w = 0; w < 16; w++)
				{
					if (weapons[pnum][w] == false) { pass = false; break; }
				}

				complete = pass;
				break;
			case ACH_COMBATMEDIC: // Set up in the FieldKit class
				if (++fieldkits[pnum] >= 20) { complete = true; }
				break;
			case ACH_TREASUREHUNTER: // Set up in the SupplyChest class
				if (++chests[pnum] >= 20) { complete = true; }
				break;
			case ACH_GOLDDIGGER: // Set up in the CoinItem class
				if (records[ACH_NAUGHTY].value[pnum] == time[pnum]) { break; }
				if (coins[pnum] >= 1000) { complete = true; }
				break;
			case ACH_STAYDEAD:
				if (++deadwounded[pnum] >= 50) { complete = true; }
				break;
			case ACH_GIBEMALL:
				if (++gibs[pnum] >= 100) { complete = true; }
				break;
			case ACH_NEAT:
				if (records[ACH_NAUGHTY].value[pnum] == time[pnum]) { break; }
				if (records[STAT_CARTRIDGES].value[pnum] == 7) { complete = true; }
				SaveEncoded(3, pnum);
				break;
			case ACH_TROPHYHUNTER:
				if (records[STAT_AWARDS].value[pnum] == 15) { complete = true; }
				SaveEncoded(3, pnum);
				break;
			case ACH_ADDICTED: // Incremented here in WorldTick function
				if (++records[STAT_PLAYTIME].value[pnum] > 36000) { complete = true; }
				SaveEncoded(3, pnum);
				break;
			case ACH_SHOVEL:
				if (++shovelkills[pnum] >= 100) { complete = true; }
				break;
			case ACH_NAUGHTY: // Set up in the BoAPlayer class's 'give' cheat handling; redundant here, but listed for completion's sake
			case ACH_DISGRACE: // Set up in the Nazi class's Die function
			case ACH_CLEARSHOT: // Set up in the Nazi class's Die function
			case ACH_CHEVALIER: // Set up in the Nazi class's Die function, with handling in DamageMobj to flag the enemy to not allow the achievement if any other weapon was used
			case ACH_PESTS: // Set up in the BoAPlayer class's Die function
			case ACH_ACCURACY: // Set up in the BulletTracer class's PostBeginPlay function and actor states
			case ACH_IRONMAN: // Set in Gutenberg C1 conversation
			case ACH_BEAMMEUP: // Set in Gutenberg C2 conversation
			default:
				complete = true;
				break;
		}

		if (complete) { UpdateRecord(pnum, a, true, silent); }

		SaveStatsToPersistent();
	}

	void SetBit(in out int variable, int bit)
	{
		variable |= (1 << bit);
	}

	void UpdateRecord(int pnum, int a, bool complete, bool silent = false, bool force = false)
	{
		if (multiplayer) return;
		if (pnum < 0 || pnum >= MAXPLAYERS || a < 0 || a >= ACH_LASTACHIEVEMENT) { return; } // Don't let this function update STAT_ trackers
		if (a >= records.Size()) { records.Resize(a + 1); } // Make the array bigger if it's not already big enough

		if (!force && records[a].complete[pnum] == complete) { return; } // Only let the player get an achievement once
		else // Set the achievement as complete
		{
			records[a].complete[pnum] = complete;
			if (complete) { records[a].value[pnum] = max(65537, time[pnum]); }
			else { records[a].value[pnum] = 0; }
		}

		SaveEncoded(a / 15, pnum);

		if (!silent && complete)
		{
			// Display the message
			if (a == ACH_NEAT) { AchievementMessage.Init(players[pnum].mo, GetTitle(a), records[a].icon, "ckeen/secret", "B_", 0xFFFFFF, "Classic", "M"); }
			else { AchievementMessage.Init(players[pnum].mo, GetTitle(a), records[a].icon, "misc/achievement"); }
		}
	}

	// Encode the value string
	void SaveEncoded(int index, int pnum = -1)
	{
		if (multiplayer) return;
		if (pnum < 0) { pnum = consoleplayer; }
		if (pnum != consoleplayer) { return; }
		String bits = BitString(true, index * 15, index * 15 + 15);

		// Save the value to the CVar
		bits = Encode(bits, 7);
		recordvar[index].SetString(bits);
	}

	// Look up the achievement description string
	String GetTitle(int a)
	{
		String lookup = String.Format("ACHIEVEMENT%i", a);
		String text = StringTable.Localize(lookup, false);
		if (lookup ~== text) { text = String.Format("Completed undefined achievement #%i", a); }

		return text;
	}

	String BitString(int encode = true, int start = 0, int end = -1)
	{
		String bits = "";
		if (end == -1 || end > records.Size()) { end = records.Size(); }

		for (int b = start; b < end; b++)
		{
			if (b - start > 0) { bits = bits .. "|"; }
			bits = String.Format("%s%i", bits, records[b].value[consoleplayer]);
		}

		return bits;
	}

	// Algorithms adapted from https://en.wikibooks.org/wiki/Algorithm_Implementation/Miscellaneous/Base64
	// Pass in v value as an offset to slightly obfuscate the encoded value (added ROT cipher, effectively)
	String Encode(String s, int v = 0)
	{
		String base64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
		String r = "";
		String p = "";
		int c = s.Length() % 3;

		if (c)
		{
			for (; c < 3; c++)
			{
				p = p .. '=';
				s = s .. "\0";
			}
		}

		for (c = 0; c < s.Length(); c += 3)
		{
			int m = (s.ByteAt(c) + v << 16) + (s.ByteAt(c + 1) + v << 8) + s.ByteAt(c + 2) + v;
			int n[] = { (m >>> 18) & 63, (m >>> 12) & 63, (m >>> 6) & 63, m & 63 };
			r = r .. base64chars.Mid(n[0], 1) .. base64chars.Mid(n[1], 1) .. base64chars.Mid(n[2], 1) .. base64chars.Mid(n[3], 1);
		}

		return r.Mid(0, r.Length() - p.Length()) .. p;
	}

	String Decode(String s, int v = 0)
	{
		String base64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

		String p = (s.ByteAt(s.Length() - 1) == 0x3D ? (s.ByteAt(s.Length() - 2) == 0x3D ? "AA" : "A") : "");
		String r = "";
		s = s.Mid(0, s.Length() - p.Length()) .. p;

		for (int c = 0; c < s.Length(); c += 4)
		{
			int c1 = base64chars.IndexOf(String.Format("%c", s.ByteAt(c))) << 18;
			int c2 = base64chars.IndexOf(String.Format("%c", s.ByteAt(c + 1))) << 12;
			int c3 = base64chars.IndexOf(String.Format("%c", s.ByteAt(c + 2))) << 6;
			int c4 = base64chars.IndexOf(String.Format("%c", s.ByteAt(c + 3)));

			int n = (c1 + c2 + c3 + c4);
			r = r .. String.Format("%c%c%c", ((n >>> 16) - v) & 127, ((n >>> 8) - v) & 127, (n - v) & 127); // Sorry extened ASCII and Unicode...  No support for you here.
		}

		return r.Mid(0, r.Length() - p.Length());
	}

	void GetStatsFromPersistent()
	{
		PersistentAchievementTracker ptracker = PersistentAchievementTracker(EventHandler.Find("PersistentAchievementTracker"));
		if (!ptracker) { return; }

		keycount = ptracker.keycount;

		for (int i = 0; i < MAXPLAYERS; i++)
		{
			pistolshots[i] = ptracker.pistolshots[i];
			knifekills[i] = ptracker.knifekills[i];
			damaged[i] = ptracker.damaged[i];
			reloads[i] = ptracker.reloads[i];
			manualreloads[i] = ptracker.manualreloads[i];
			surrenders[i] = ptracker.surrenders[i];
			grenades[i] = ptracker.grenades[i];
			totalgrenades[i] = ptracker.totalgrenades[i];
			exhaustion[i] = ptracker.exhaustion[i];
			lastminedeath[i] = ptracker.lastminedeath[i];
			minedeaths[i] = ptracker.minedeaths[i];
			zombies[i] = ptracker.zombies[i];
			fieldkits[i] = ptracker.fieldkits[i];
			chests[i] = ptracker.chests[i];
			deadwounded[i] = ptracker.deadwounded[i];
			gibs[i] = ptracker.gibs[i];
			coins[i] = ptracker.coins[i];
			shovelkills[i] = ptracker.shovelkills[i];

			for (int w = 0; w < 16; w++)
			{
				weapons[i][w] = ptracker.weapons[i][w];
			}

			for (int s = 0; s < 2; s++)
			{
				shots[i][s] = ptracker.shots[i][s];
			}
		}
	}

	void SaveStatsToPersistent()
	{
		PersistentAchievementTracker ptracker = PersistentAchievementTracker(EventHandler.Find("PersistentAchievementTracker"));
		if (!ptracker) { return; }

		ptracker.keycount = keycount;

		for (int i = 0; i < MAXPLAYERS; i++)
		{
			ptracker.pistolshots[i] = pistolshots[i];
			ptracker.knifekills[i] = knifekills[i];
			ptracker.damaged[i] = damaged[i];
			ptracker.reloads[i] = reloads[i];
			ptracker.manualreloads[i] = manualreloads[i];
			ptracker.surrenders[i] = surrenders[i];
			ptracker.grenades[i] = grenades[i];
			ptracker.totalgrenades[i] = totalgrenades[i];
			ptracker.exhaustion[i] = exhaustion[i];
			ptracker.lastminedeath[i] = lastminedeath[i];
			ptracker.minedeaths[i] = minedeaths[i];
			ptracker.zombies[i] = zombies[i];
			ptracker.fieldkits[i] = fieldkits[i];
			ptracker.chests[i] = chests[i];
			ptracker.deadwounded[i] = deadwounded[i];
			ptracker.gibs[i] = gibs[i];
			ptracker.coins[i] = coins[i];
			ptracker.shovelkills[i] = shovelkills[i];

			for (int w = 0; w < 16; w++)
			{
				ptracker.weapons[i][w] = weapons[i][w];
			}

			for (int s = 0; s < 2; s++)
			{
				ptracker.shots[i][s] = shots[i][s];
			}
		}
	}

	override void UITick()
	{
		if (multiplayer) return;
		if (!players[consoleplayer].mo) { lastTimeSent = 0; return; }
		int now = SystemTime.Now();
		if (now != lastTimeSent)
		{
			EventHandler.SendNetworkEvent("time", now);
			lastTimeSent = now;
		}
	}

}

// Persistent tracker to allow tracking certain stats across level changes
class PersistentAchievementTracker : EventHandler
{
	// Local to this map and serialized with it, never copied to the next map.
	int infightingKills;

	override void WorldThingDamaged(WorldEvent e)
	{
		// Use the lethal damage source: a source-less death can leave the
		// victim's previous target in place in WorldThingDied.
		if (multiplayer || e.Thing.health > 0 || e.Thing.bCorpse || !e.Thing.CountsAsKill()) { return; }
		let killer = e.DamageSource;
		if (killer && !killer.player && killer.bIsMonster && killer != e.Thing)
		{
			infightingKills++;
		}
	}

	int pistolshots[MAXPLAYERS];
	int knifekills[MAXPLAYERS];
	int damaged[MAXPLAYERS];
	int reloads[MAXPLAYERS];
	int manualreloads[MAXPLAYERS];
	int surrenders[MAXPLAYERS];
	int grenades[MAXPLAYERS];
	int totalgrenades[MAXPLAYERS];
	int exhaustion[MAXPLAYERS];
	int lastminedeath[MAXPLAYERS];
	int minedeaths[MAXPLAYERS];
	int shots[MAXPLAYERS][2];
	int zombies[MAXPLAYERS];
	bool weapons[MAXPLAYERS][16];
	int fieldkits[MAXPLAYERS];
	int chests[MAXPLAYERS];
	int deadwounded[MAXPLAYERS];
	int gibs[MAXPLAYERS];
	int coins[MAXPLAYERS];
	int keycount;
	int shovelkills[MAXPLAYERS];
}
