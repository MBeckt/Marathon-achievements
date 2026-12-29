"""Apply the trilogy rule/state bridge to a dedicated Aleph One build."""
def connect(here,edit,include,source):
    wad='Files/game_wad.cpp'
    edit(wad,'#include "cseries.h"','#include "cseries.h"\n#include "ba_campaign.hpp"')
    edit(wad,'\tgame_is_networked= network;', '\tgame_is_networked= network;\n\tba::save_parent={};')
    edit(wad,'\t\tif(found_map)\n\t\t\tset_map_file(map_parent, false);',
         '\t\tba::save_parent.restore(parent_checksum,found_map);\n'
         '\t\tif(found_map)\n\t\t\tset_map_file(map_parent, false);')
    edit(wad,'header.parent_checksum= read_wad_file_checksum(MapFileSpec);',
         'header.parent_checksum= game_is_networked ? read_wad_file_checksum(MapFileSpec) :\n'
         '                            ba::save_parent.for_save(read_wad_file_checksum(MapFileSpec));')
    ach='Misc/achievements.cpp'
    lua='Lua/lua_script.cpp'
    # The upstream game is already built with the child transport in Release.
    # Use it only inside the official launcher, with no linked Steam SDK.
    include(ach,'achievements.h')
    edit(ach,'#include "steamshim_child.h"\n#endif',
         '#include "steamshim_child.h"\n#else\n'+(here/'campaign.inc').read_text(encoding='utf8')+'\n#endif')
    edit(ach,'\tstd::string lua;\n\n#ifdef HAVE_STEAM','''    std::string lua;
#ifndef HAVE_STEAM
    if (!ba::live || get_game_controller()!=_single_player || !ba::has_plugin()) return {};
    if (ba::custom) {
        return R"SCENARIO('''+(here/'scenario.lua').read_text(encoding='utf8')+''')SCENARIO";
    }
    if (!ba::enabled || !ba::genuine_map()) return {};
    switch (ba::edition->id) {
        case ba::GameId::marathon: lua =
            #include "m1_achievements.lua"
            ; break;
        case ba::GameId::durandal: lua =
            #include "m2_achievements.lua"
            ; break;
        case ba::GameId::infinity: lua =
            #include "inf_achievements.lua"
            ; break;
        default: break;
    }
#endif
#ifdef HAVE_STEAM''')
    edit(ach,'\tlogNote("achievement: posting %s", key.c_str());','''#ifndef HAVE_STEAM
    if (!ba::enabled || ba::custom || get_game_controller()!=_single_player) return;
    ba::commend(key);
    if (STEAMSHIM_alive() &&
        ba::campaign.earned_now(ba::goal_bit(key),ba::prefs.steam_goals)) {
        STEAMSHIM_setAchievement(key.c_str(), 1);
    }
#else
    logNote("achievement: posting %s", key.c_str());
#endif''')
    # Never grant a solo mod access to the private achievements state.
    edit(lua,'#include "achievements.h"','#include "achievements.h"\n#include "extensions.h"')
    edit(lua,'\tauto lua = Achievements::instance()->get_lua();','''#ifndef HAVE_STEAM
    extern bool game_is_being_replayed();
    const bool solo=get_game_controller()==_single_player && !game_is_networked && !game_is_being_replayed();
    const bool allowed=solo && !ba::save_parent.missing && !states.count(_lua_netscript) && ba::has_plugin();
    const bool classic=allowed && !states.count(_embedded_lua_script) && ba::genuine_map();
    const bool physics=classic && ba::edition->physics_ok(get_physics_file_checksum());
    ba::activate(solo,allowed,classic && physics);
    ba::campaign.begin(ba::prefs.steam_goals,solo,classic,physics,allowed);
#endif
    auto lua = Achievements::instance()->get_lua();''')
    edit(lua,'''	if (lua.size())
	{
		if (states.count(_embedded_lua_script)''','''    if (lua.size())
    {
#ifndef HAVE_STEAM
        if (solo && allowed) {
            LoadLuaScript(lua.data(),lua.size(),_achievements_lua_script);
            return;
        }
        return;
#endif
        if (states.count(_embedded_lua_script)''')
    # The additional binding is private to AchievementsLuaState. A solo mod
    # has no API for writing a goal or approving itself.
    marker='\t\tlua_register(State(), "set_achievement", [](lua_State* L) {'
    edit(lua,marker,'''#ifndef HAVE_STEAM
        lua_register(State(), "ba_campaign", [](lua_State* L) {
            auto& policy=ba::campaign;
            if (lua_gettop(L)==4)
                policy.confirm(int(luaL_checkinteger(L,1)),lua_toboolean(L,2)!=0,lua_toboolean(L,3)!=0,
                               ba::goal_bit(luaL_checkstring(L,4)));
            if (lua_gettop(L)==1 && lua_isnil(L,1)) policy.allowed&=~policy.deck;
            lua_pushboolean(L,policy.eligible(ba::prefs.steam_goals));
            lua_pushboolean(L,ba::prefs.medals);
            lua_pushinteger(L,policy.epoch);
            return 3;
        });
#endif
'''+marker)
    edit(lua,'\t\tstates.erase(_achievements_lua_script);',
         '\t\tba::campaign.stop();\n\t\tba::campaign.run=ba::Run::console;\n\t\tstates.erase(_achievements_lua_script);')
    patch_history(here,edit,source)
    transport(edit)

def transport(edit):
    edit('shell.cpp','\tinitialize_game_state();',
         '\tinitialize_game_state();\n#ifndef HAVE_STEAM\n    ba::read_tracking();\n#endif')
    edit('shell.cpp','\tSTEAMSHIM_deinit();',
         '\tSTEAMSHIM_deinit();\n#else\n    ba::close_steam();')
    edit('shell.cpp','\t\texecute_timer_tasks(machine_tick_count());',
         '#ifndef HAVE_STEAM\n        ba::poll_steam();\n#endif\n\t\texecute_timer_tasks(machine_tick_count());')
    # The shell's timer loop is suspended while a modal dialog owns the
    # event queue. Drain replies there too, including nested preferences.
    edit('Misc/sdl_dialogs.cpp','bool dialog::process_events()\n{','''bool dialog::process_events()
{
#ifndef HAVE_STEAM
    ba::poll_steam();
#endif''')
    # Avoid a line of debug output per presentation and zero-initialize
    # upstream's message padding for achievement reads and writes.
    child='Misc/steamshim_child.cpp'
    edit(child,'#define DEBUGPIPE 1','#define DEBUGPIPE 0')
    # On a lost Windows launcher, let the next read detect EOF. The normal
    # child pump then closes its handles instead of spinning on a dead pipe.
    edit(child,'return (PeekNamedPipe(fd, NULL, 0, NULL, &avail, NULL) && (avail > 0));',
         'return !PeekNamedPipe(fd, NULL, 0, NULL, &avail, NULL) || (avail > 0);')
    edit(child,'event.epochsecs = (long long unsigned) *((uint64 *) buf);',
         'memcpy(&event.epochsecs,buf,sizeof(uint64));')
    for fn in ('get','set'):
        sig='void STEAMSHIM_'+fn+'Achievement(const char *name'+(', const int enable' if fn=='set' else '')+')\n{\n'
        edit(child,sig+'    uint8 buf[256];',sig+'    uint8 buf[256]={};')

def patch_history(here,edit,source):
    import re
    # Keep every stock event predicate. Only replace the common restore prologue,
    # attach the observation guard and handle missing projectiles safely.
    def template(name):
        return (here/name).read_text(encoding='utf8').strip()
    for game,(prefix,checks) in enumerate((
        ('m1','Level.map_checksum==969'),
        ('m2','Level.map_checksum==0x2d71ccb4 or Level.map_checksum==0x5e0ba590'),
        ('inf','Level.map_checksum%4294967296==0xa80e94b1')),1):
        rules=f'Misc/{prefix}_achievements.lua'
        old=source(rules)
        start=old.index('function got_achievement')
        init=old.index('function Triggers.init(restored)')
        after=old.index('   end\n',old.index('   if Game.difficulty.index <'))+len('   end\n')
        history=template('history.lua').replace('@GAME@',str(game)).replace('@MAP_OK@',checks)
        title=('marathon','durandal','infinity')[game-1]
        group=template('catalog.hpp').split(f'Goal {title}[]={{',1)[1].split('};',1)[0]
        events=re.findall(r'\{"(ACH_[A-Z0-9_]+)"[^\n]*Need::event\}',group)
        if len(events)!=5: raise ValueError(f'{title} requires a reviewed list of independent events')
        history=history.replace('@IMMEDIATE@',','.join(k+'=true' for k in events))
        head=history+'\n\n'+old[init:old.index('   if Game.ticks == 0',init)]
        edit(rules,old[start:after],head+'   if not boot(restored) then Triggers={} return end\n')
        edit(rules,')LUA"',template('observe.lua')+'\n)LUA"')
        if game==1:
            edit(rules,'      local_player._took_grenade_damage = false\n','')
            edit(rules,'if Level.index == 16 and Game._initial_level == 0 then',
                 'if not restored and Level.index == 16 and Game._initial_level == 0 then')
            edit(rules,'and projectile.type == "fist"', 'and projectile and projectile.type == "fist"')
            edit(rules,'      victim._took_grenade_damage = true',
                 '      victim._took_grenade_damage = true\n      ba_campaign(nil)')
        if game==2:
            for name in ('eivb_idle','we_idle','iiharl_idle'):
                head='function '+name+'()'
                edit(rules,head,head+'\n   if not new_entry() then return end')
            edit(rules,'      Level._surfs_up_over = true','      Level._surfs_up_over = true\n      ba_campaign(nil)',2)
        if game==3:
            edit(rules,'function es2_idle()', 'function es2_idle()\n   if not new_entry() then return end')
            edit(rules,'   Players[0]._accivi_over = true','   Players[0]._accivi_over = true\n   ba_campaign(nil)')
            edit(rules,'and projectile.type == "missile"', 'and projectile and projectile.type == "missile"')
