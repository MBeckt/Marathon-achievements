-- Run in a fresh Lua 5.3+ state, from the checkout or unpacked package.
local file=io.open("scenario.lua","rb") or assert(io.open("Source/scenario.lua","rb"))
local rules=file:read("*a")
file:close()
local tests=0
local function trial(name,options,actions,expected)
    local calls={}
    local o=options
    local p={local_=true,dead=false,z=0,polygon={floor={height=0}},monster={type={class=12}}}
    local game={replay=o.replay,_goals_active=not o.inactive,_goals_map=o.map or 777,
        _goals_deck=o.level or 2,_goals_clean=o.clean,_goals_kills=o.kills,
        _goals_air=89,restore_saved=function() return not o.missing end}
    local tracking=not o.off
    local epoch=0
    local world={
        Players=function()
            local next_player=p
            return function()
                local result=next_player
                next_player=nil
                return result
            end
        end,
        Level={map_checksum=777,index=2,completed=o.finish},
        Game=game,
        campaign_tracking=function() return tracking,epoch end,
        campaign_event=function(event,value,deck)
            assert(deck==2 and tracking)
            calls[#calls+1]=event..(value~=1 and tostring(math.floor(value)) or "")
        end
    }
    assert(load(rules,"scenario goals","t",world))()
    local function toggle()
        tracking=not tracking
        epoch=epoch+1
    end
    world.Triggers.init(o.resume==true)
    if actions then actions(world.Triggers,p,toggle) end
    if world.Triggers.cleanup then world.Triggers.cleanup() end
    local got=table.concat(calls," ")
    assert(got==expected,name.." gave ["..got.."] instead of ["..expected.."]")
    tests=tests+1
    print("PASS "..name)
end

local function terminal(t,p)
    t.terminal_enter(nil,{})
    t.terminal_enter(nil,p)
end
local function hit(t,p)
    t.player_damaged(p,nil,nil,nil,7)
end
local function fly(t,p,n)
    p.z=.2
    for _=1,n do t.idle() end
end
local function kills(t,p)
    local enemy={type={enemies={[12]=true}}}
    t.monster_killed(enemy,{})
    t.monster_killed({type={enemies={[12]=false}}},p)
    t.monster_killed({player=true},p)
    t.monster_killed(enemy,p)
end
trial("enter and finish", {finish=true},nil,"enter complete clean")
trial("unfinished", {},nil,"enter")
trial("local terminal", {},terminal,"enter terminal")
trial("no entrance on resume",{resume=true},terminal,"terminal")
trial("live hostile only",{},kills,"enter kills")
trial("kill count on resume",{resume=true,kills=9},kills,"kills10")
trial("missing save starts fresh",{resume=true,kills=9,missing=true},kills,"kills")
trial("different deck starts fresh",{resume=true,kills=9,level=1},kills,"kills")
trial("different map starts fresh",{resume=true,kills=9,map=37},kills,"kills")
trial("three whole seconds",{},function(t,p) fly(t,p,90) end,"enter air air2 air3")
trial("reset flight on restore",{resume=true},function(t,p) fly(t,p,1) end,"")
trial("floor and teleport break flight",{},function(t,p)
    fly(t,p,29)
    p.z=0 t.idle()
    fly(t,p,29)
    p.teleporting=true t.idle()
    p.teleporting=false
    fly(t,p,29)
end,"enter")
trial("damage disqualifies clean", {finish=true},hit,"enter complete")
trial("damage to another player", {finish=true},function(t) hit(t,{}) end,"enter complete clean")
trial("zero damage", {finish=true},function(t,p) t.player_damaged(p,nil,nil,nil,0) end,"enter complete clean")
trial("death before exit", {finish=true},function(_,p) p.dead=true end,"enter")
trial("unknown health history",{resume=true,finish=true},nil,"complete")
trial("clean save",{resume=true,finish=true,clean=true},nil,"complete clean")
trial("prior damage",{resume=true,finish=true,clean=false},nil,"complete")
trial("inactive save",{resume=true,finish=true,inactive=true,clean=true},nil,"complete")
trial("inactive start",{off=true,finish=true},terminal,"")
trial("enable during play",{off=true,finish=true},function(t,p,toggle)
    terminal(t,p)
    toggle()
    terminal(t,p)
end,"terminal complete")
trial("disable before cleanup",{finish=true},function(_,_,toggle) toggle() end,"enter")
trial("restart observation",{resume=true,kills=9,clean=true,finish=true},function(t,p,toggle)
    toggle() toggle()
    kills(t,p)
end,"kills complete")
trial("replay",{replay=true,finish=true},nil,"")
assert(tests==25)
print("DONE "..tests)
