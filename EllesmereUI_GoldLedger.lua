if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
--------------------------------------------------------------------------------
--  EllesmereUI_GoldLedger.lua -- the one gold record shared by Bags and DataBars.
--
--  ACCOUNT-level, NOT the profile: it lists the player's characters and
--  balances, and a profile copy would ride export strings (EllesmereUI_Profiles
--  FULL_EXPORT_EXCLUDED keeps this key out of full-account exports too).
--
--  EllesmereUIDB.goldLedger = {
--      warband  = { money, updated },    -- nil until first successful read
--      tracking = false,                 -- account-wide preference
--      factionMode = "all" | "faction", -- Forever character list scope
--  }
--  Each character's balance is in the roster (EllesmereUI.Chars):
--  chars[guid].gold = { money, updated, alias }; the name, realm and class are
--  the entry's own. GL.Chars() lists them by roster key.
--  money is copper. A character's entry is only ever written by that character
--  while it is online, so an offline entry is its balance at logout.
--
--  A second source fills the gaps: while the alt-inventory addon that the Bags
--  offline views read is loaded, a character this record holds no balance for
--  is listed with that addon's balance, under that addon's own key. Nothing of
--  it is copied: a character's own balance is recorded when it next logs in,
--  with `alias` (the key that addon lists it under) so its copy there is never
--  listed beside it. goldLedger.dropped holds the keys of that addon the player
--  removed from the list.
--
--  The ledger owns money tracking for every module: one tracking switch
--  (IsTracking / SetTracking, account-wide) and one set of money events,
--  registered only while a module is Register()ed. Modules never register
--  PLAYER_MONEY / ACCOUNT_MONEY themselves; they get a callback after the
--  ledger has recorded. With the switch off nothing is written and only
--  PLAYER_MONEY stays registered, so displays and live reads keep working.
--
--  Built lazily: EllesmereUI.GetGoldLedger() creates it on the first call, and
--  only a module that is actually loading calls it. A setup with neither Bags
--  nor DataBars never builds the ledger, however modules get enabled or
--  disabled.
--------------------------------------------------------------------------------

local EUI = _G.EllesmereUI
local built

local function Build()
    local GL = {}

    local type, pairs = type, pairs
    local issecretvalue = issecretvalue

    local function IsUsable(v)
        return type(v) == "number" and not (issecretvalue and issecretvalue(v))
    end

    -- "Name-Realm": a character name never contains a hyphen, a realm name can (Azjol-Nerub).
    local function SplitKey(key)
        local name, realm = key:match("^([^%-]+)%-(.+)$")
        return name or key, realm
    end

    --------------------------------------------------------------------------------
    --  The second source, through its public api. Read only while it is loaded
    --  and ready; every call into it that takes data is guarded.
    --------------------------------------------------------------------------------
    local function Other()
        local s = _G.Syndicator
        local api = type(s) == "table" and type(s.API) == "table" and s.API or nil
        if api and api.IsReady and api.IsReady() then return api end
    end

    -- The key it lists the current character under.
    local function OtherKey(api)
        local key = api.GetCurrentCharacter and api.GetCurrentCharacter()
        return type(key) == "string" and key or nil
    end

    -- Saved character records can extend the API's list for management. Read
    -- only the character inventory, never guild, warband or inventory records.
    local function OtherInventory()
        local data = _G.SYNDICATOR_DATA
        local chars = type(data) == "table" and data.Characters
        return type(chars) == "table" and chars or nil
    end

    local function OtherRecord(src)
        if type(src) == "table" and type(src.details) == "table" and IsUsable(src.money) then
            return src.money, src.details
        end
    end

    local function OtherChar(api, key, management, stored)
        if api and type(api.GetByCharacterFullName) == "function" then
            local ok, src = pcall(api.GetByCharacterFullName, key)
            if ok then
                local money, d = OtherRecord(src)
                if money ~= nil then
                    if management or type(d.show) ~= "table" or d.show.gold ~= false then return money, d end
                    return nil
                end
            end
        end
        if management then return OtherRecord(stored) end
    end

    -- Two spellings of one realm differ by spaces and hyphens only
    -- ("Azjol-Nerub", "AzjolNerub").
    local function Fold(realm)
        return type(realm) == "string" and realm:gsub("[%s%-]", "") or ""
    end

    -- The realm one of its characters is listed under, and that realm folded.
    -- `spelled` maps a folded realm to this record's spelling of it. WoW Forever
    -- lists by ruleset: a realm of this character's ruleset takes its name.
    local function OtherRealm(d, spelled)
        local realm = d.realm or d.realmNormalized
        if EUI.IS_FOREVER then
            local suffix = EUI.RealmRulesetSuffix(realm)
            if suffix and suffix == EUI.RealmRulesetSuffix(GetRealmName()) then realm = EUI.RealmGroupName() end
        end
        local fold = Fold(realm)
        return spelled[fold] or (type(realm) == "string" and realm) or nil, fold
    end

    --------------------------------------------------------------------------------
    --  One-time absorb of the legacy stores:
    --    EllesmereUIDB.characterGold  (Bags)     { gold, lastUpdated, class, classColor }
    --    EllesmereUIDB.dataBarsGold   (DataBars) { currentMoney, class, realm, name }
    --    EllesmereUIDB.warbandGold    (Bags)     { gold, lastUpdated }
    --  Neither store carries both a balance and a trustworthy age, so when both
    --  know a character and disagree the DataBars value wins (written on every
    --  PLAYER_MONEY, ungated) and the entry has no age until that character next
    --  plays. Runs lazily from Data(); idempotent, and the old keys are dropped.
    --  Builds key -> entry, then files the balance and who it is into the roster.
    --------------------------------------------------------------------------------
    local function MigrateLegacy(db, ledger)
        local bags, dbars, wband = db.characterGold, db.dataBarsGold, db.warbandGold
        if bags == nil and dbars == nil and wband == nil then return end
        local chars = {}

        if type(bags) == "table" then
            for key, e in pairs(bags) do
                if type(key) == "string" and type(e) == "table" and IsUsable(e.gold) and e.gold >= 0 then
                    local name, realm = SplitKey(key)
                    chars[key] = { money = e.gold, class = e.class, name = name, realm = realm,
                        updated = IsUsable(e.lastUpdated) and e.lastUpdated or nil }
                end
            end
        end
        if type(dbars) == "table" then
            for key, e in pairs(dbars) do
                if type(key) == "string" and type(e) == "table" and IsUsable(e.currentMoney) and e.currentMoney >= 0 then
                    local cur = chars[key]
                    local name, realm = SplitKey(key)
                    if cur and cur.money == e.currentMoney then
                        cur.class = cur.class or e.class
                        cur.name, cur.realm = e.name or cur.name, e.realm or cur.realm
                    else
                        chars[key] = { money = e.currentMoney, class = e.class,
                            name = e.name or name, realm = e.realm or realm }
                    end
                end
            end
        end
        if type(wband) == "table" and IsUsable(wband.gold) and wband.gold >= 0 and not ledger.warband then
            ledger.warband = { money = wband.gold, updated = IsUsable(wband.lastUpdated) and wband.lastUpdated or nil }
        end

        local roster = EUI.Chars()
        if not roster then return end
        local guid = EUI.CharGUID()
        local name = guid and UnitName("player")
        if type(name) ~= "string" or (issecretvalue and issecretvalue(name))
            or name == UNKNOWNOBJECT then name = nil end
        local current = {}
        if name then
            local realms = { EUI.RealmGroupName(), GetRealmName(), GetNormalizedRealmName and GetNormalizedRealmName() }
            for _, realm in pairs(realms) do
                if type(realm) == "string" and realm ~= "" then current[name .. "-" .. realm] = true end
            end
        end
        -- Prefer the newest dated balance when legacy aliases disagree.
        for key, e in pairs(chars) do
            if current[key] then
                local best = current.entry
                if not best or (e.updated or 0) > (best.updated or 0)
                    or ((e.updated or 0) == (best.updated or 0) and key < current.key) then
                    current.entry, current.key = e, key
                end
            end
        end
        if current.entry then chars[guid] = chars[guid] or current.entry end
        for key, e in pairs(chars) do
            if not current[key] then
                local c = roster[key]
                if type(c) ~= "table" then c = {}; roster[key] = c end
                if c.gold == nil then c.gold = { money = e.money, updated = e.updated } end
                c.name, c.realm, c.class = c.name or e.name, c.realm or e.realm, c.class or e.class
            end
        end

        db.characterGold, db.dataBarsGold, db.warbandGold = nil, nil, nil
    end

    -- Bags used to keep the tracking switch per profile (addons.EllesmereUIBags.enableGoldTracking).
    -- Absorbed once: a profile that had it off turns it off for the account, and the key goes.
    -- Later sessions skip it, so an imported profile cannot flip the account switch.
    local function AbsorbTrackingSwitch(db, ledger)
        if ledger.trackingMigrated or type(db.profiles) ~= "table" then return end
        for _, pd in pairs(db.profiles) do
            local addons = type(pd) == "table" and pd.addons
            local bags = type(addons) == "table" and addons.EllesmereUIBags
            if type(bags) == "table" and bags.enableGoldTracking ~= nil then
                if bags.enableGoldTracking == false then ledger.tracking = false end
                bags.enableGoldTracking = nil
            end
        end
        ledger.trackingMigrated = true
    end

    --- The ledger table. Never nil; a throwaway table if the account DB is somehow
    --- absent (never assign the global here: a pre-SavedVariables call could
    --- shadow the real table).
    function GL.Data()
        local db = _G.EllesmereUIDB
        if type(db) ~= "table" then return {} end
        local ledger = db.goldLedger
        if type(ledger) ~= "table" then
            ledger = {}
            db.goldLedger = ledger
        end
        MigrateLegacy(db, ledger)
        AbsorbTrackingSwitch(db, ledger)
        if type(ledger.tracking) ~= "boolean" then ledger.tracking = true end
        return ledger
    end

    --- The current character's roster key (its GUID), or nil while it cannot be read.
    GL.CharKey = EUI.CharGUID

    --- Every recorded balance: { [roster key] = { money, updated, name, realm, class, faction } },
    --- copies with the roster entry's name, realm and class (read only). After
    --- them, under the second source's keys and marked `other`, its characters
    --- that have no balance here: one is the same character as a recorded one
    --- when its key is that entry's alias, when it is the current character, or
    --- when name and realm match (an entry recorded before it had an alias; the
    --- name is compared whole and by its first word, since WoW Forever's full
    --- name carries a surname).
    local function CollectChars(localOnly, management)
        local ledger = GL.Data()
        local out = {}
        local seen, mine, spelled = {}, {}, {}
        for key, c in pairs(EUI.Chars() or {}) do
            local g = type(c) == "table" and c.gold
            if type(g) == "table" and IsUsable(g.money) then
                out[key] = { money = g.money, updated = g.updated, name = c.name, realm = c.realm, class = c.class, faction = c.faction, hidden = g.hidden }
                if g.alias then seen[g.alias] = true end
                local fold = Fold(c.realmKey or c.realm)
                if spelled[fold] == nil then spelled[fold] = c.realm end
                if type(c.name) == "string" then
                    if not management or fold ~= "" then mine[c.name .. "\n" .. fold] = true end
                    if not management then
                        mine[(c.name:match("^%S+") or c.name) .. "\n" .. fold] = true
                    end
                end
            end
        end

        if localOnly then return out end
        local api = Other()
        local inventory = management and OtherInventory() or nil
        local list
        if api and type(api.GetAllCharacters) == "function" then
            local ok, value = pcall(api.GetAllCharacters)
            if ok and type(value) == "table" then list = value end
        end
        if not list and not inventory then return out end
        local selfKey, me = EUI.CharGUID(), api and OtherKey(api)
        if me and selfKey and out[selfKey] then seen[me] = true end
        local dropped = ledger.dropped
        local function AddOther(key)
            if type(key) ~= "string" or out[key] or seen[key] or (dropped and dropped[key]) then return end
            local money, d = OtherChar(api, key, management, inventory and inventory[key])
            if money == nil then return end
            local name, realm, fold
            if management then
                local keyName, keyRealm = SplitKey(key)
                name = type(d.character) == "string" and d.character or keyName
                realm = d.realm or d.realmNormalized or keyRealm
                fold = Fold(d.realmNormalized or realm)
            else
                name = type(d.character) == "string" and d.character or key
                realm, fold = OtherRealm(d, spelled)
            end
            if not mine[name .. "\n" .. fold] then
                out[key] = { money = money, name = name, realm = realm, class = d.className, other = true,
                    hidden = ledger.hiddenOthers and ledger.hiddenOthers[key] }
            end
        end
        if list then for _, key in ipairs(list) do AddOther(key) end end
        if inventory then for key in pairs(inventory) do AddOther(key) end end
        return out
    end

    function GL.Chars(localOnly)
        return CollectChars(localOnly, false)
    end

    -- Management uses the available inventory, independent of display settings.
    function GL.Inventory(localOnly)
        return CollectChars(localOnly, true)
    end

    -- Visibility belongs to the gold record so roster adoption carries it to the GUID.
    -- Syndicator-only entries have no local gold record and keep a ledger mask.
    function GL.IsShown(key)
        local c = (EUI.Chars() or {})[key]
        local gold = type(c) == "table" and c.gold
        if type(gold) == "table" then return gold.hidden ~= true end
        local hidden = GL.Data().hiddenOthers
        return not (hidden and hidden[key])
    end

    function GL.SetShown(key, show)
        local c = (EUI.Chars() or {})[key]
        local gold = type(c) == "table" and c.gold
        local hidden = not show and true or nil
        if type(gold) == "table" then
            gold.hidden = hidden
        else
            local ledger = GL.Data()
            local inventory = OtherInventory()
            if (ledger.dropped and ledger.dropped[key])
                or OtherChar(Other(), key, true, inventory and inventory[key]) == nil then return end
            if hidden and not ledger.hiddenOthers then ledger.hiddenOthers = {} end
            if ledger.hiddenOthers then ledger.hiddenOthers[key] = hidden end
        end
    end

    function GL.ShownChars()
        local chars = GL.Chars()
        for key, c in pairs(chars) do
            if c.hidden then chars[key] = nil end
        end
        return chars
    end

    -- WoW Forever has separate faction economies. Unknown saved faction data
    -- stays unknown and is omitted from this view until that character logs in.
    function GL.FactionChars(chars)
        if not EUI.IS_FOREVER then return chars end
        if GL.FactionMode() == "all" then return chars end
        local faction = UnitFactionGroup("player")
        local filtered = {}
        if faction ~= "Alliance" and faction ~= "Horde" then return filtered end
        for key, c in pairs(chars or {}) do
            if c.faction == faction then filtered[key] = c end
        end
        return filtered
    end

    function GL.FactionMode()
        local mode = GL.Data().factionMode
        if mode == "all" or mode == "faction" then return mode end
        return "all"
    end

    function GL.SetFactionMode(mode)
        GL.Data().factionMode = mode == "all" and "all" or "faction"
    end

    -- The only places the modules touch the money APIs. A secret or non-number
    -- read comes back nil, so no caller ever does arithmetic on one.
    local function LiveMoney()
        local money = GetMoney()
        if IsUsable(money) then return money end
    end

    -- Readable at any time, not only with the warband bank open.
    local function LiveWarband()
        local bank = C_Bank
        if not (bank and bank.FetchDepositedMoney and Enum and Enum.BankType) then return nil end
        local money = bank.FetchDepositedMoney(Enum.BankType.Account)
        if IsUsable(money) then return money end
    end

    --- The current character's balance, for display. Does not write the ledger
    --- (writing is the caller's call; the switch can turn tracking off). When the
    --- live read is unusable, falls back to the last stored balance; nil if neither.
    function GL.Money()
        local money = LiveMoney()
        if money then return money end
        local e = EUI.CharData("gold")
        return e and e.money
    end

    --- The warband bank balance, for display. Live when the read is usable,
    --- otherwise the last stored balance, otherwise the second source's; nil if
    --- never seen. Does not write.
    function GL.WarbandMoney()
        local money = LiveWarband()
        if money then return money end
        local w = GL.Data().warband
        if w then return w.money end
        local api = Other()
        if api and api.GetWarband then
            local ok, bank = pcall(api.GetWarband, 1)
            if ok and type(bank) == "table" and IsUsable(bank.money) then return bank.money end
        end
    end

    --- Store the current character's balance. `money` defaults to a live read.
    --- Returns the balance, or nil when the read was unusable (secret or not a
    --- number); a failed read never overwrites a good entry. Nothing is written
    --- while tracking is off, but the balance is still returned.
    function GL.RecordCharacter(money)
        if money == nil then money = LiveMoney() end
        if not IsUsable(money) then return nil end
        if not GL.IsTracking() then return money end
        GL.Data()
        local e = EUI.CharData("gold", true)
        if not e then return money end
        local first = e.money == nil
        e.money, e.updated = money, time()
        local api = Other()
        local alias = api and OtherKey(api)
        if alias then
            e.alias = alias
            local hidden = first and GL.Data().hiddenOthers
            if hidden and hidden[alias] then
                e.hidden, hidden[alias] = true, nil
            end
        end
        return money
    end

    --- Store the warband bank balance. An unusable read (secret or not a number)
    --- changes nothing and the stored value stays.
    function GL.RecordWarband()
        if not GL.IsTracking() then return nil end
        local money = LiveWarband()
        if not money then return nil end
        local ledger = GL.Data()
        local w = ledger.warband
        if not w then w = {}; ledger.warband = w end
        w.money, w.updated = money, time()
        return money
    end

    --- An existing account with no explicit choice keeps its legacy behavior.
    function GL.IsTracking()
        return GL.Data().tracking == true
    end

    function GL.SetTracking(on)
        local ledger = GL.Data()
        ledger.tracking = on == true
        GL.SyncEvents()
        if ledger.tracking then
            GL.RecordCharacter()
            GL.RecordWarband()
        end
    end

    --------------------------------------------------------------------------------
    --  Money events. One frame, registered only while a module is Register()ed.
    --  Tracking on: PLAYER_MONEY, ACCOUNT_MONEY, BANKFRAME_OPENED and
    --  PLAYER_ENTERING_WORLD, each recorded before the callbacks run.
    --  Tracking off: PLAYER_MONEY alone, so displays can repaint; nothing is
    --  recorded and nothing else runs.
    --  Writes from these events are coalesced: the first event of a burst starts a
    --  0.5s timer and one write then stores the latest values, so a flurry of
    --  PLAYER_MONEY (looting, vendor sweeps) costs one table write.
    --  Callbacks run immediately, fn(event, money): the live balance for
    --  character events, nil for warband ones. Display code reads live values.
    --------------------------------------------------------------------------------
    local consumers, consumerCount = {}, 0
    local eventFrame

    function GL.SyncEvents()
        if not eventFrame then return end
        eventFrame:UnregisterAllEvents()
        if consumerCount == 0 then return end
        eventFrame:RegisterEvent("PLAYER_MONEY")
        if GL.IsTracking() then
            eventFrame:RegisterEvent("ACCOUNT_MONEY")
            eventFrame:RegisterEvent("BANKFRAME_OPENED")
            eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
        end
    end

    local WRITE_DELAY = 0.5
    local dirtyChar, dirtyWarband, flushQueued

    local function FlushWrites()
        flushQueued = false
        if dirtyChar then dirtyChar = false; GL.RecordCharacter() end
        if dirtyWarband then dirtyWarband = false; GL.RecordWarband() end
    end

    local function NotifyConsumers(event, money)
        for _, fn in pairs(consumers) do
            if fn ~= true then
                local ok, err = pcall(fn, event, money)
                if not ok then geterrorhandler()(err) end
            end
        end
    end

    function GL.NotifyChanged()
        NotifyConsumers("GOLD_LEDGER_CHANGED")
    end

    local function OnMoneyEvent(_, event)
        local money
        if event ~= "ACCOUNT_MONEY" and event ~= "BANKFRAME_OPENED" then
            money = LiveMoney()
            if GL.IsTracking() then dirtyChar = true end
        end
        if event ~= "PLAYER_MONEY" then dirtyWarband = true end
        if (dirtyChar or dirtyWarband) and not flushQueued then
            flushQueued = true
            C_Timer.After(WRITE_DELAY, FlushWrites)
        end
        NotifyConsumers(event, money)
    end

    --- Start money tracking for `owner` (any unique key). `fn` is optional.
    --- Registering twice for one owner just replaces its callback.
    function GL.Register(owner, fn)
        if consumers[owner] == nil then consumerCount = consumerCount + 1 end
        consumers[owner] = fn or true
        if not eventFrame then
            eventFrame = CreateFrame("Frame")
            eventFrame:SetScript("OnEvent", OnMoneyEvent)
        end
        GL.SyncEvents()
        if GL.IsTracking() then
            GL.RecordCharacter()
            GL.RecordWarband()
        end
    end

    function GL.Unregister(owner)
        if consumers[owner] == nil then return end
        consumers[owner] = nil
        consumerCount = consumerCount - 1
        GL.SyncEvents()
    end

    -- The second source's keys in `list` join the removed ones (all of them, or
    -- only those `before` does not hold).
    local function DropOthers(ledger, list, before)
        for key, e in pairs(list) do
            if e.other and not (before and before[key]) then
                local dropped = ledger.dropped
                if not dropped then dropped = {}; ledger.dropped = dropped end
                dropped[key] = true
            end
        end
    end

    --- Drop a character the player no longer has (renamed, deleted, transferred),
    --- by its key in GL.Chars(): its balance here, and the second source's
    --- listing of it (the row itself, or the copy the balance here stood for).
    function GL.Forget(key)
        local ledger = GL.Data()
        local before = GL.Chars()
        local row = before[key]
        if row and row.other then
            DropOthers(ledger, { [key] = row })
        else
            EUI.ForgetCharField(key, "gold")
            DropOthers(ledger, GL.Chars(), before)
        end
    end

    -- Delete only local gold fields. Keep the roster and all foreign saved data.
    function GL.DeleteHistory(keys)
        local ledger, roster = GL.Data(), EUI.Chars() or {}
        local current = EUI.CharGUID()
        local removed = false
        for key in pairs(keys) do
            local c = roster[key]
            local gold = type(c) == "table" and c.gold
            if type(gold) == "table" then
                -- Suppress only a proven Syndicator alias in this ledger's view.
                -- Syndicator keeps its own record intact.
                local alias = gold.alias
                if not alias and key == current then
                    local api = Other()
                    alias = api and OtherKey(api)
                end
                if not alias and type(c.name) == "string" and type(c.realm) == "string" then
                    alias = c.name .. "-" .. c.realm
                end
                if alias then
                    if not ledger.dropped then ledger.dropped = {} end
                    ledger.dropped[alias] = true
                end
                c.gold = nil
                if key == current then dirtyChar = false end
                removed = true
            end
        end
        if removed then GL.NotifyChanged() end
        return removed
    end

    --- Wipe every character and the warband figure; the second source's
    --- characters leave the list too, until each next logs in.
    function GL.Reset()
        local ledger = GL.Data()
        ledger.warband = nil
        EUI.ClearCharField("gold")
        DropOthers(ledger, GL.Chars())
    end

    return GL
end

function EUI.GetGoldLedger()
    if not built then built = Build() end
    return built
end
