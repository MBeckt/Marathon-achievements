-- Local-only achievement state. It has no Steam submission binding.
-- The solo mod and the HUD each keep their usual Lua state.
Triggers = {}
local player, window
local function emit(event, value)
    campaign_event(event, value or 1, Level.index)
end

-- Scoring can be toggled in play. A new observation period starts empty.
-- A clean level needs a complete, uninterrupted damage record.
local function tracking()
    local active, serial = campaign_tracking()
    if serial ~= window then
        window = serial
        Game._goals_active = active
        Game._goals_kills, Game._goals_air = 0, 0
        Game._goals_clean = false
    end
    return active
end

function Triggers.init(restored)
    if Game.replay then Triggers = {} return end
    for p in Players() do if p.local_ then player=p break end end
    if not player then Triggers = {} return end
    local active
    active, window = campaign_tracking()
    local continued = restored and Game.restore_saved() and active and
        Game._goals_active == true and Game._goals_map == Level.map_checksum and
        Game._goals_deck == Level.index
    if not continued then
        Game._goals_map, Game._goals_deck = Level.map_checksum, Level.index
        Game._goals_kills = 0
        Game._goals_clean = active and not restored
    end
    Game._goals_active, Game._goals_air = active, 0
    if active and not restored then emit("enter") end
end

function Triggers.terminal_enter(_,p)
    if tracking() and p==player then emit("terminal") end
end
function Triggers.monster_killed(m,attacker)
    if tracking() and attacker==player and m and not m.player and
        m.type.enemies[player.monster.type.class] then
        Game._goals_kills=(Game._goals_kills or 0)+1
        emit("kills",Game._goals_kills)
    end
end
function Triggers.player_damaged(victim,_,_,_,amount)
    if tracking() and victim==player and (amount==nil or amount>0) then Game._goals_clean=false end
end
function Triggers.idle()
    if not tracking() then return end
    if not player.dead and not player.teleporting and player.z>player.polygon.floor.height+.01 then
        Game._goals_air=Game._goals_air+1
        if Game._goals_air%30==0 then emit("air",Game._goals_air/30) end
    else Game._goals_air=0 end
end
function Triggers.cleanup()
    if tracking() and Level.completed and player and not player.dead then
        emit("complete")
        if Game._goals_clean==true then emit("clean") end
    end
end
