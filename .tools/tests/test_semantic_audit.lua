if EUI_CLIENT_BLOCKED then return end
assert(_VERSION == "Lua 5.1")

local function build(client, secondClient, secondTarget, secondKey)
    local controls = {}
    local profile = { party = {}, raid = {} }
    local function add(label, target, key)
        controls[#controls + 1] = {
            label = label,
            set = function(value) profile[target][key] = value end,
        }
    end
    if client == "Retail" then add("Show Group Numbers", "raid", "showGroup") end
    if client == secondClient then add("Display Group IDs", secondTarget, secondKey) end
    return controls, profile
end

local controls, profile = build("Retail", "Retail", "raid", "showGroup")
assert(#controls == 2 and controls[1].label ~= controls[2].label)
controls[1].set(true)
assert(profile.raid.showGroup == true)
controls[2].set(false)
assert(profile.raid.showGroup == false, "Both visible controls write the same effective setting")

controls, profile = build("Retail", "Retail", "party", "showGroup")
assert(#controls == 2)
controls[1].set(true)
controls[2].set(false)
assert(profile.raid.showGroup == true and profile.party.showGroup == false,
    "The same key on separate targets is independent")

for _, client in ipairs({ "Retail", "Forever" }) do
    controls, profile = build(client, "Forever", "raid", "showGroup")
    assert(#controls == 1, "Client-exclusive variants never coexist")
    controls[1].set(true)
    assert(profile.raid.showGroup == true)
end
