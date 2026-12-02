// Single-player death input is decided in play scope. Save files and menus
// are local UI state; never consult them on a multiplayer peer or in a demo.
class BoADeathRecovery : StaticEventHandler
{
    enum ERecoveryRequest { NoRequest, ReloadRequest, StartRequest }
    PlayerPawn corpse;
    int requestId, requestKind, campaign;
    bool useHeld;
    ui int shown, sampledCampaign;
    ui bool sampled;
    ui Array<String> previousUUIDs;

    override void NewGame() { campaign++; }
    override void WorldLoaded(WorldEvent e)
    {
        corpse = null; requestKind = NoRequest; useHeld = false;
        if (e.IsSaveGame) campaign++;
    }

    static void CheckUse(PlayerPawn p)
    {
        if (multiplayer || demoplayback || !p.player || p.player.mo != p || sv_norespawn) return;
        let h = BoADeathRecovery(StaticEventHandler.Find('BoADeathRecovery'));
        if (!h) return;
        bool pressed = (p.player.cmd.buttons & BT_USE) != 0;
        if (!pressed) { h.useHeld = false; return; }
        int state = p.player.playerstate;
        if (state != PST_ENTER && state != PST_REBORN) return;
        bool cp = G_SkillPropertyInt(SKILLP_PlayerRespawn) != 0;
        if (state == PST_REBORN && (!cp || Actor.GetReplacement("BoARetryMarker") == "BoARetryEnabled" ||
            BoACoopCheckpoint.FindSoloCheckpoint())) return;
        p.player.playerstate = PST_DEAD;
        if (!h.useHeld || h.corpse != p)
        {
            h.corpse = p; h.requestKind = cp ? StartRequest : ReloadRequest;
            h.requestId++;
        }
        h.useHeld = true;
    }

    override void UiTick()
    {
        if (multiplayer || demoplayback || !players[consoleplayer].mo) return;
        if (!sampled || sampledCampaign != campaign)
        {
            // A new campaign has a fresh engine-generated UUID; old saves,
            // even saves for this map, are not evidence of a current save.
            previousUUIDs.Clear();
            let m = SavegameManager.GetManager(); m.ReadSaveStrings();
            for (int i=0; i<m.SavegameCount(); i++)
            {
                let n = m.GetSavegame(i);
                if (n && n.UUID.Length() && previousUUIDs.Find(n.UUID) == previousUUIDs.Size())
                    previousUUIDs.Push(n.UUID);
            }
            sampled = true; sampledCampaign = campaign;
        }
        if (!requestKind || shown == requestId || Menu.GetCurrentMenu() ||
            !corpse || players[consoleplayer].mo != corpse || corpse.health > 0) return;
        shown = requestId;
        if (requestKind == StartRequest) { Menu.SetMenu('BoAMissingCheckpoint'); return; }
        let mgr = SavegameManager.GetManager();
        // A newly scanned directory can contain a save copied from a different
        // game. Only saves already known to the engine may be automatic targets.
        bool hadCachedSaves = mgr.SavegameCount() > 0;
        mgr.ReadSaveStrings();
        int current = -1, candidates = 0, usable = 0;
        for (int i=0; i<mgr.SavegameCount(); i++)
        {
            let n = mgr.GetSavegame(i);
            if (!n || !n.Filename.Length() || n.bOldVersion || n.bMissingWads) continue;
            // The engine caches its menu list. Confirm the file is still readable.
            mgr.ExtractSaveData(i);
            bool exists = mgr.SaveCommentString.Length() != 0;
            mgr.UnloadSaveData();
            if (!exists) continue;
            usable++;
            if (n.UUID.Length() && previousUUIDs.Find(n.UUID) == previousUUIDs.Size())
            { current = i; if (++candidates > 1) break; }
        }
        if (candidates == 1 && hadCachedSaves) mgr.LoadSavegame(current);
        else if (usable) Menu.SetMenu('LoadGameMenu');
        else Menu.SetMenu('BoAMissingSave');
    }

    override void NetworkProcess(ConsoleEvent e)
    {
        if (multiplayer || e.Name != "boa.death.confirm" || e.Player != consoleplayer ||
            e.Args[0] != requestId || e.Args[1] != requestKind || !requestKind ||
            !corpse || players[e.Player].mo != corpse || corpse.player.playerstate != PST_DEAD) return;
        if (requestKind == StartRequest) corpse.player.playerstate = PST_REBORN;
        // A same-map transition would restore the dead snapshot on a persistent
        // hub. Use the engine's no-save new-level path there instead.
        else if ((level.clusterflags & LevelLocals.CLUSTER_HUB) && !(level.info.flags2 & LEVEL2_FORGETSTATE))
            corpse.player.playerstate = PST_ENTER;
        else level.ChangeLevel(level.MapName, 0, CHANGELEVEL_NOINTERMISSION | CHANGELEVEL_RESETHEALTH | CHANGELEVEL_RESETINVENTORY);
        requestKind = NoRequest;
    }
}

class BoADeathRecoveryMenu : ListMenu
{
    override void Drawer()
    {
        // The native list, its cursor and its mouse hitboxes use clean 320x200
        // menu coordinates. Anchor the radio-message frame to that same grid.
        int cx = Screen.GetWidth() / 2, cy = Screen.GetHeight() / 2;
        int sx = CleanXfac, sy = CleanYfac;
        int halfWidth = 144;
        DrawToHUD.DrawFrame("FRAME_", cx - halfWidth*sx, cy - 49*sy,
            2*halfWidth*sx, 98*sy, 0x1b1b1b, 1, 0.94,
            flags: DrawToHUD.TEX_NOSCALE, scale: sx);
        Screen.Dim(0x909090, 0.65, cx - 128*sx, cy - 7*sy, 256*sx, sy);
        if (mDesc.mSelectedItem >= 0)
        {
            double y = mDesc.mItems[mDesc.mSelectedItem].GetY();
            Screen.Dim(0x808080, 0.25, cx - 128*sx,
                int(cy + (y - 101)*sy), 256*sx, 16*sy);
        }
        Super.Drawer();
    }


    override bool MenuEvent(int key, bool fromController)
    {
        if (key == MKEY_Enter && mDesc.mSelectedItem >= 0)
        {
            Name choice = mDesc.mItems[mDesc.mSelectedItem].GetAction();
            if (choice == 'BoADeathConfirm' || choice == 'BoADeathMain' || choice == 'BoADeathCancel')
            {
                let h = BoADeathRecovery(StaticEventHandler.Find('BoADeathRecovery'));
                Close();
                if (choice == 'BoADeathMain') Menu.SetMenu('MainMenu');
                else if (choice == 'BoADeathConfirm' && h)
                    EventHandler.SendNetworkEvent("boa.death.confirm",h.requestId,h.requestKind);
                return true;
            }
        }
        return Super.MenuEvent(key, fromController);
    }
}
