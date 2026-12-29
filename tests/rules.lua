-- SPDX-License-Identifier: GPL-3.0-or-later
-- Isolated fixtures against all three exact compiled scripts. "set_achievement"
-- below writes only to a Lua array. There are no platform or profile bindings.
local cases,seen=0,{{},{},{}}
string.index=4 -- simulate Aleph One's difficulty mnemonic plus .index
local hard,normal="total carnage",{index=2}
local function test(g,l,opt,expected,play)
    local game=catalog[g]
    local got={}
    local poly={index=opt.inside or 0,z=0}
    local p={local_=true,teleporting=opt.teleporting,life=100,z=0,x=0,polygon=poly,monster={polygon=poly},items={["fusion pistol"]=1},
        _took_grenade_damage=opt.injured,_fusion_pistols=opt.carry,_accivi_over=opt.lost}
    local sim={steam=not opt.disabled,pc=opt.pc,window=0}
    local platforms=setmetatable({[1]={active=false,ceiling_height=1,minimum_ceiling_height=1,tag={index=2},has_been_activated=true}},
      {__call=function(a) local i=0 return function() i=i+1 return a[i] end end})
    local st={ticks=opt.new and 0 or 200,replay=opt.replay,
        difficulty=opt.easy and normal or hard,_min_difficulty=opt.low and normal or hard,
        _initial_level=opt.origin or 0,_partial=opt.partial,_ma_edition=opt.game,_ma_deck=opt.deck,
        restore_saved=function() return not opt.missing end,restore_passed=function() return not opt.missing end}
    if opt.no_diff then st._min_difficulty=nil end
    local env=setmetatable({
        Game=st, Level={index=l,completed=opt.complete,_surfs_up_over=opt.lost,
            map_checksum=opt.map or game.map,
            calculate_completion_state=function() return opt.fail and "unfinished" or "finished" end},
        Players={[0]=p}, Platforms=platforms,
        MonsterClasses={[1024]={}},MonsterTypes={[38]={}},ProjectileTypes={[14]={},[16]={}},
        ba_campaign=function(...)
            local origin,clean,tc,key=...
            if select("#",...)==4 then sim.origin=origin sim.clean=clean sim.tc=tc sim.key=key end
            if select("#",...)==1 then sim.clean=false end
            return sim.steam,sim.pc,sim.window
        end,
        set_achievement=function(key)
            assert(sim.steam or sim.pc)
            got[#got+1]=key:sub(5)
            seen[g][key]=true
        end
    },{__index=_G})
    assert(load(game.script,"campaign"..g,"t",env))()
    env.Triggers.init(opt.restore or false)
    local t=env.Triggers
    if play then play(t,p,sim,platforms,st) end
    if t.cleanup then t.cleanup() end
    local sig=g.."/"..l.." case "..(cases+1)
    assert(table.concat(got,",")==expected,sig..": "..table.concat(got,",").." expected "..expected)
    if opt.clean~=nil then assert(sim.clean==opt.clean,sig.." proof") end
    cases=cases+1
end
local function tap(name,...)
    local args={...}
    return function(t,p) if t[name] then t[name](table.unpack(args)) end end
end
local function terminal(t,p) if t.terminal_enter then t.terminal_enter({index=1},p) end end
local function rifle(t,p) if t.got_item then t.got_item("assault rifle",p) end end
local function travel(poly)
    return function(t,p) p.monster.polygon.index=poly if t.idle then t.idle() end end
end
local old={restore=true,missing=true}
local ok={complete=true}
local restart={new=true}
local function join(t,p,s) s.window=s.window+1 s.steam=true t.postidle() end
test(1,1,{},'BIGGER_GUN',rifle)
test(1,1,old,'',rifle)
test(1,1,{restore=true,partial=1},'',rifle)
test(1,2,old,'INFAMOUS',function(t,p) p.polygon.index=204 terminal(t,p) end)
test(1,2,{disabled=true},'INFAMOUS',function(t,p,s) join(t,p,s) p.polygon.index=203 terminal(t,p) end)
test(1,3,old,'DEFEND_SQUISH',function(t,p) p.life=-1 p.polygon.index=32 t.player_damaged(p,nil,nil,"crushing") end)
test(1,8,{},'WARN_EARTH',terminal)
test(1,8,{fail=true},'',terminal)
test(1,13,ok,'LAWFUL_GOOD')
test(1,13,{restore=true,complete=true,clean=false},'')
test(1,13,{restore=true,complete=true,injured=false,clean=true},'LAWFUL_GOOD')
test(1,13,{restore=true,complete=true,injured=true,clean=false},'')
test(1,13,{complete=true,clean=false},'',function(t,p) t.player_damaged(p,p,nil,"explosion") end)
test(1,14,old,'LAVA',function(t,p) p.life=-1 t.player_damaged(p,nil,nil,"lava") end)
test(1,16,{},'ALIEN_SHIP')
test(1,16,{restore=true},'')
test(1,22,{},'PFHOR_CYBORG',tap("monster_killed",{type="alien leader"}))
test(1,23,old,'SLAP_FIGHT',function(t,p)
    t.monster_killed({type={class="hulk"}},p,nil)
    t.monster_killed({type={class="hulk"}},p,{type="fist"})
end)
test(1,4,old,'FLY',function(t,p) p.z=1 for i=1,210 do t.idle() end end)
test(1,4,old,'',function(t,p,s)
    p.z=1 for i=1,200 do t.idle() end
    s.steam=false s.window=1 t.idle() join(t,p,s)
    for i=1,209 do t.idle() end
end)
test(1,26,ok,'VICTORY,TOTAL_VICTORY')
test(1,26,{complete=true,low=true},'VICTORY')
test(1,26,{restore=true,complete=true,game=2},'')
test(1,26,{complete=true,no_diff=true},'')
test(1,26,{complete=true,disabled=true},'')
test(1,26,{complete=true,disabled=true,pc=true},'VICTORY,TOTAL_VICTORY')
test(2,0,restart,'CHIPS',tap("tag_switch"))
test(2,0,{restore=true,missing=true,map=0x5e0ba590},'CHIPS',tap("tag_switch"))
test(2,0,{fail=true},'',tap("tag_switch"))
test(2,4,old,'SPHT_TALK',terminal)
test(2,4,{disabled=true},'SPHT_TALK',function(t,p,s) terminal(t,p) join(t,p,s) terminal(t,p) end)
test(2,5,{},'VID_BUOY',terminal)
test(2,5,{restore=true,carry=1,clean=true},'VID_BUOY',terminal)
test(2,5,{restore=true,carry=0},'',terminal)
test(2,5,{restore=true,missing=true,clean=false},'',terminal)
test(2,5,old,'EVERYWHERE',travel(256))
test(2,5,{restore=true,inside=256},'',travel(256))
test(2,5,{restore=true,inside=256},'EVERYWHERE',function(t,p)
    t.idle() travel(12)(t,p) travel(256)(t,p)
end)
test(2,9,{},'CITADEL',travel(14))
test(2,9,old,'',travel(14))
test(2,13,{},'SURFS_UP',travel(146))
test(2,13,{restore=true,deck=13},'SURFS_UP',travel(146))
test(2,13,{restore=true,clean=false},'',travel(146))
test(2,13,{restore=true,deck=13,lost=true,clean=false},'',travel(146))
test(2,13,{clean=false},'',function(t,p) t.projectile_created({owner={player=p},type='missile'}) travel(146)(t,p) end)
test(2,13,{clean=false},'',function(t,p) t.platform_activated({index=29}) travel(146)(t,p) end)
test(2,16,{},'DURANDAL',tap('projectile_switch'))
test(2,16,old,'',tap('projectile_switch'))
test(2,21,{},'THOTH',terminal)
test(2,21,old,'',terminal)
test(2,27,old,'OATH',tap('light_activated',{index=15}))
test(2,1,old,'HIGH_ENERGY',function(t)
    t.monster_damaged({type="mother of all hunters",vitality=0},nil,"fusion",499)
    t.monster_damaged({type="mother of all hunters",vitality=-2},nil,"fusion",500)
end)
test(2,27,ok,'VICTORY,TOTAL_VICTORY')
test(2,27,{complete=true,low=true},'VICTORY')
test(2,27,{restore=true,complete=true,missing=true},'')
test(3,1,{},'INSTIGATION',tap('terminal_enter',{index=0}))
test(3,1,old,'',tap('terminal_enter',{index=0}))
test(3,2,old,'FILM_BUFF',function(t,p) p.items.shotgun=1 p.items.smg=1 t.got_item() end)
test(3,5,old,'DREAM_MONSTER',function(t)
    t.monster_killed({type="major defender"},nil,nil)
    t.monster_killed({type="major defender"},nil,{type="missile"})
end)
test(3,6,{},'ACME',tap('projectile_switch'))
test(3,9,old,'THING_WHAT_KICKS',function(t)
    t.platform_activated({index=28,permutation=1}) t.platform_activated({index=33,permutation=1})
end)
test(3,9,old,'',function(t,p,s)
    t.platform_activated({index=28,permutation=1}) s.steam=false s.window=1 t.postidle() join(t,p,s)
    t.platform_activated({index=33,permutation=1})
end)
test(3,10,old,'CYCLICAL',function(t,p) p.teleporting=true travel(63)(t,p) end)
test(3,12,{},'NAW_MAN',tap('platform_activated',{index=259}))
test(3,16,old,'PATHS',function(t) for i=0,6 do t.terminal_enter({index=i}) end end)
test(3,16,old,'',function(t) for i=0,5 do t.terminal_enter({index=i}) end end)
test(3,17,{},'BY_COMMITTEE',tap('projectile_switch'))
test(3,19,{},'CONVERTED_PRIEST',tap('platform_switch'))
test(3,19,{restore=true,deck=19},'CONVERTED_PRIEST',tap('platform_switch'))
test(3,19,{restore=true,clean=false},'',tap('platform_switch'))
test(3,19,{clean=false},'',function(t) t.projectile_switch(nil,{index=2598}) end)
test(3,19,{clean=false},'',travel(639))
test(3,24,ok,'VICTORY,TOTAL_VICTORY')
test(3,24,{origin=30,complete=true},'')
test(3,32,ok,'VIDMASTER')
test(3,32,{origin=30,complete=true},'VIDMASTER')
test(3,32,{origin=30,low=true,complete=true},'')
test(3,32,{origin=30,easy=true,complete=true},'')
test(3,32,{origin=31,complete=true},'')
test(3,32,{origin=30,complete=true,missing=true},'')
-- Local-only play, interruptions and a subsequent Steam opt-in.
local local_only={pc=true,disabled=true}
local function gap(t,p,s)
    s.pc=false t.postidle()
    s.pc=true t.postidle()
end
test(1,4,local_only,"",function(t,p,s)
    p.z=1 for i=1,200 do t.idle() end
    s.pc=false p.z=0 for i=1,60 do t.idle() end
    s.pc=true p.z=1 for i=1,209 do t.idle() end
end)
test(1,4,local_only,"FLY",function(t,p,s)
    gap(t,p,s) p.z=1 for i=1,210 do t.idle() end
end)
test(1,1,local_only,"",function(t,p,s) gap(t,p,s) rifle(t,p) end)
test(1,2,local_only,"INFAMOUS,INFAMOUS",function(t,p,s)
    p.polygon.index=204 terminal(t,p) terminal(t,p) join(t,p,s) terminal(t,p)
end)
test(2,4,local_only,"SPHT_TALK",function(t,p,s) terminal(t,p) join(t,p,s) end)
test(2,4,local_only,"SPHT_TALK,SPHT_TALK",function(t,p,s)
    terminal(t,p) terminal(t,p) join(t,p,s) terminal(t,p)
end)
test(2,5,{disabled=true},"",function(t,p,s)
    travel(256)(t,p) s.pc=true t.postidle() t.idle()
end)
test(2,5,{disabled=true},"EVERYWHERE",function(t,p,s)
    travel(256)(t,p) s.pc=true t.postidle() t.idle() travel(0)(t,p) travel(256)(t,p)
end)
test(2,5,local_only,"EVERYWHERE,EVERYWHERE",function(t,p,s)
    travel(256)(t,p) join(t,p,s) t.idle() travel(0)(t,p) travel(256)(t,p)
end)
test(2,13,local_only,"",function(t,p,s) gap(t,p,s) travel(146)(t,p) end)
test(3,1,local_only,"",function(t,p,s) gap(t,p,s) t.terminal_enter({index=0}) end)
test(3,19,local_only,"",function(t,p,s) gap(t,p,s) t.platform_switch() end)
test(3,10,{disabled=true},"",function(t,p,s)
    p.teleporting=true travel(63)(t,p) join(t,p,s) t.idle()
end)
test(3,16,local_only,"PATHS,PATHS",function(t,p,s)
    for i=0,6 do t.terminal_enter({index=i}) end
    join(t,p,s)
    for i=0,6 do t.terminal_enter({index=i}) end
end)
test(3,9,local_only,"THING_WHAT_KICKS",function(t,p,s)
    t.platform_activated({index=28,permutation=1})
    t.platform_activated({index=33,permutation=1})
    join(t,p,s) t.platform_activated({index=33,permutation=1})
end)
test(3,10,{restore=true,teleporting=true,inside=63},"",function(t) t.idle() end)
test(3,10,{restore=true,teleporting=true,inside=63},"CYCLICAL",function(t,p)
    t.idle() p.teleporting=false t.idle() p.teleporting=true t.idle()
end)
local total=0
for g=1,3 do
    for _,id in ipairs(catalog[g].keys) do
        assert(seen[g][id],"untested "..id)
        seen[g][id]=nil total=total+1
    end
    assert(not next(seen[g]),"uncatalogued goal")
    test(g,0,{replay=true},"",function(t) assert(not next(t)) end)
    test(g,0,{map=99999},"",function(t) assert(not next(t)) end)
end
print("PASS "..total.." campaign events across "..cases.." save and rule fixtures")
