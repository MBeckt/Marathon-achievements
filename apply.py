"""Make a dedicated achievements-only Aleph One from release-20260930.
No combat companion, script override, input rewrite, or level data is loaded.
"""
from pathlib import Path
import sys, subprocess
here=Path(__file__).resolve().parent
from bridge import connect

root=Path(sys.argv[1]).resolve()
src=root/'Source_Files'
def git(*args):
    return subprocess.check_output(['git','-C',str(root),*args]).decode('utf-8').replace('\r\n','\n')
if git('rev-parse','HEAD').strip()!='fc4c274359088614b58c91af5daa541504cb50cf':
    raise SystemExit('Use a clean tag release-20260930 checkout')
if '--refresh' not in sys.argv[2:] and git('status','--porcelain'):
    raise SystemExit('Use a clean build directory')
edits={}
def edit(name, old, new, n=1):
    if name not in edits: edits[name]=git('show','HEAD:Source_Files/'+name)
    data=edits[name]
    if data.count(old)!=n: raise ValueError((name,old[:96],n,data.count(old)))
    edits[name]=data.replace(old,new)
def include(name,header):
    token='#include "'+header+'"'
    edit(name,token,token+'\n#include "standalone.hpp"')
def file(name):
    return (here/name).read_text(encoding='utf8')

connect(here,edit,include,lambda name:git('show','HEAD:Source_Files/'+name))
ver='Misc/alephversion.h'
edit(ver,'A1_DATE_VERSION "20250930"','A1_DATE_VERSION "20260930"')
edit(ver,'A1_DISPLAY_NAME "Aleph One"','A1_DISPLAY_NAME "Marathon Achievements 2.0"')
for dest in ['Misc/sdl_dialogs.cpp','Misc/preferences.cpp','shell.cpp','Lua/lua_script.cpp','XML/Plugins.cpp']:
    token=next(s for s in git('show','HEAD:Source_Files/'+dest).splitlines() if s.startswith('#include "'))
    edit(dest,token,token+'\n#include "standalone.hpp"')
# The companion plug-in provides declarations, never a solo or HUD Lua script.
include('XML/Plugins.h','FileHandler.h')
edit('XML/Plugins.h','struct Plugin {','''struct Plugin {
    std::string campaign_goals;
    std::vector<ba::Challenge> challenges;''')
plug='XML/Plugins.cpp'
key='\t\t\t\troot.read_attr("minimum_version", Data.required_version);'
edit(plug,key,key+'''
                // Keep this host free of the combat mod if a player has
                // both products installed. This affects this process only.
                if (Data.name=="UESC - Brutal Aleph") return true;
                if (Data.name=="Marathon Achievements" && Data.version=="2.0")
                    root.read_attr("campaign_goals",Data.campaign_goals);
                for (const InfoTree& item:root.children_named("challenge")) {
                    ba::Challenge goal;
                    if (!item.read_attr("id",goal.id) || !item.read_attr("event",goal.event) ||
                        !item.read_attr("label",goal.label)) continue;
                    if (item.count("<xmlattr>")) {
                        if (item.get_child("<xmlattr>").count("map") && !item.read_attr("map",goal.map)) continue;
                        if (item.get_child("<xmlattr>").count("level") && !item.read_attr("level",goal.level)) continue;
                        if (item.get_child("<xmlattr>").count("target") && !item.read_attr("target",goal.target)) continue;
                    }
                    const std::string safe="abcdefghijklmnopqrstuvwxyz0123456789_-";
                    const std::set<std::string> events={"enter","terminal","kills","complete","clean","air"};
                    if (goal.id.empty() || goal.id.size()>32 || goal.id.find_first_not_of(safe)!=std::string::npos ||
                        goal.label.empty() || goal.label.size()>42 || goal.label.find_first_of("\\r\\n\\t")!=std::string::npos ||
                        !events.count(goal.event) || goal.target<1 || goal.target>9999 || goal.level< -1 || goal.level>32767 ||
                        (goal.target>1 && goal.event!="kills" && goal.event!="air") ||
                        (goal.event=="enter" && goal.level<0)) continue;
                    if (Data.challenges.size()<128) Data.challenges.push_back(goal);
                }
''')
key='\tPluginLoader loader;'
edit(plug,key,key+'''
    // The portable launcher only adds a plug-in search directory. Keep the
    // engine's normal scenario path, enabled solo script and HUD untouched.
    if (!ba::plugin_directory.empty()) {
        FileSpecifier packs(ba::plugin_directory);
        loader.ParseDirectory(packs);
    }
    for (const auto& folder:ba::workshop) {
        FileSpecifier packs(folder);
        loader.ParseDirectory(packs);
    }
''')
shell='shell.cpp'
edit(shell,'\tPlugins::instance()->enumerate();','''    ba::connect_steam(shell_options.directory);
    ba::query_mods(Scenario::instance()->GetName());
    // Reuse the engine's UTF-16 to UTF-8 handling for Windows downloads.
    ba::plugin_directory=a1_getenv("MA_PLUGIN_PATH");
    Plugins::instance()->enumerate();''')
key='static void handle_game_key(const SDL_Event &event)\n{'
edit(shell,key,key+'''
    if (event.key.keysym.sym==SDLK_F8 && (event.key.keysym.mod & KMOD_CTRL) &&
        ba::live && !game_is_networked && !Console::instance()->input_active() && player_controlling_game()) {
        if (!event.key.repeat && !player_in_terminal_mode(local_player_index)) {
            pause_game();
            ba::show_in_game();
            resume_game();
        }
        return;
    }
''')
ach='Misc/achievements.cpp'
edit(ach,'void set_steam_tracking(bool selected)', '''void query_mods(const std::string& scenario)
{
    if (!campaign.linked) return;
    STEAMSHIM_queryWorkshopItemMod(scenario);
    const double timeout=DisplayClock::seconds()+3.0;
    while (STEAMSHIM_alive() && DisplayClock::seconds()<timeout) {
        if (const auto* reply=STEAMSHIM_pump()) {
            if (reply->type==SHIMEVENT_BYE) { campaign.linked=false; break; }
            if (reply->type==SHIMEVENT_WORKSHOP_QUERY_ITEM_SUBSCRIBED_RESULT) {
                if (reply->items_subscribed.result_code==1) {
                    for (const auto& item:reply->items_subscribed.items)
                        if (item.item_type==ItemType::Plugin && !item.install_folder_path.empty())
                            workshop.push_back(item.install_folder_path);
                }
                break;
            }
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(8));
    }
}
void set_steam_tracking(bool selected)''')
lua='Lua/lua_script.cpp'
edit(lua,'\tL_Dispatch(std::bind(&LuaState::Cleanup, std::placeholders::_1));',
     '\tL_Dispatch(std::bind(&LuaState::Cleanup, std::placeholders::_1));\n    ba::finish();')
edit(lua,'        lua_register(State(), "ba_campaign",', '''        if (ba::custom) {
            // There is no Steam function in a custom campaign state.
            lua_register(State(), "campaign_tracking", [](lua_State* L) {
                lua_pushboolean(L,ba::custom && ba::prefs.challenges && ba::campaign.run!=ba::Run::console);
                lua_pushinteger(L,ba::challenge_window);
                return 2;
            });
            lua_register(State(), "campaign_event", [](lua_State* L) {
                ba::local_event(luaL_checkstring(L,1),static_cast<int>(luaL_checkinteger(L,2)),
                                static_cast<int>(luaL_checkinteger(L,3)));
                return 0;
            });
            return;
        }
        lua_register(State(), "ba_campaign",''')
pref='Misc/preferences.cpp'
key='void handle_preferences(void)\n{'
edit(pref,key,file('menus.inc')+'\n'+key)
edit(pref,'\tplacer->add(w_player);','''    if (ba::has_plugin())
        placer->dual_add(new w_button("ACHIEVEMENTS",goal_preferences,&d),d);
    placer->add(w_player);''')
# Use the player's chosen preferences as defaults, then keep changes private.
edit(pref,'\tFileSpec += name;', '\tFileSpec += name+" - Achievements";',2)
key='\tbool opened = FileSpec.Open(OFile);'
edit(pref,key,key+'''
    if (!opened) {
        FileSpec.SetToPreferencesDir();
        FileSpec+=name;
        opened=FileSpec.Open(OFile);
    }''')

for path,data in edits.items():
    header='// Modified for Marathon Achievements 2.0, 2026-12-30. See README.txt.\n'
    text=('\ufeff'+header+data[1:]) if data.startswith('\ufeff') else header+data
    if text!=(src/path).read_text(encoding='utf8'):
        (src/path).write_text(text,encoding='utf8',newline='\n')
for name in ('standalone.hpp','ba_campaign.hpp','catalog.hpp'):
    data=file(name)
    dest=src/name
    if not dest.exists() or data!=dest.read_text(encoding='utf8'):
        dest.write_text(data,encoding='utf8',newline='\n')
print('Patched',len(edits),'units for Marathon Achievements')
