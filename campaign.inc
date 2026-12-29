// SPDX-License-Identifier: GPL-3.0-or-later
// Compiled in achievements.cpp. Reuse the upstream Aleph One child and
// installed Classic Marathon launcher. No Steamworks DLL in this process.
#include "steamshim_child.h"
#include "game_wad.h"
#include "Scenario.h"
#include <cstdlib>
#include <filesystem>
#include <thread>

namespace ba {
namespace {
std::string original_dir;
bool attached=false;
double next_poll=0, refresh_at=0;

void read_goals()
{
    if (!prefs.steam_goals || !campaign.linked) return;
    for (unsigned i=0; i<edition->count; ++i) STEAMSHIM_getAchievement(goal_key(i));
    refresh_at=DisplayClock::seconds()+15;
}
void receive_goals()
{
    // Limit the work done in a game frame. Never write results from the
    // profile, the menu, a lookup reply, or a save migration.
    for (unsigned n=0; n<32; ++n) {
        const auto* e=STEAMSHIM_pump();
        if (!e) break;
        switch (e->type) {
            case SHIMEVENT_BYE:
                campaign.linked=false;
                campaign.stop();
                return;
            case SHIMEVENT_GETACHIEVEMENT:
                if (prefs.steam_goals && e->okay) {
                    const auto bit=goal_bit(e->name);
                    campaign.observed(bit,e->ivalue!=0);
                }
                break;
            case SHIMEVENT_SETACHIEVEMENT:
                if (!e->okay || !e->ivalue) campaign.failed=true;
                break;
            case SHIMEVENT_STATSSTORED:
                campaign.stored(e->okay!=0);
                read_goals();
                break;
            default: break;
        }
    }
    if (!STEAMSHIM_alive()) { campaign.linked=false; campaign.stop(); }
    if (campaign.begin_store()) STEAMSHIM_storeStats();
}
}
bool genuine_map()
{
    if (!edition->accepts(get_current_map_checksum()) ||
        Scenario::instance()->GetID()!=edition->scenario) return false;
    if (!campaign.linked) return true;
    // Never accept a custom map that reuses a stock header.
    try {
        std::error_code ec;
        return !original_dir.empty() && std::filesystem::equivalent(
            std::filesystem::u8path(get_map_file().GetPath()),
            std::filesystem::u8path(original_dir)/edition->map,ec) && !ec;
    } catch (...) { return false; }
}
void connect_steam(const std::string& directory)
{
    edition=&identify(Scenario::instance()->GetID());
    const char* detected=std::getenv("MA_STEAM_GAME");
    const char* context=std::getenv("SteamAppId");
    const char* via=std::getenv("BA_OFFICIAL_LAUNCH");
    if (!via || std::string(via)!="1" || !context || !detected ||
        !correct_context(*edition,context,detected) ||
        directory.empty() || !STEAMSHIM_init()) return;
    // The official child protocol provides the actual install directory.
    // App identity comes from Steam and the checked sibling executable.
    attached=true;
    STEAMSHIM_getGameInfo();
    const double timeout=DisplayClock::seconds()+2.0;
    while (STEAMSHIM_alive() && DisplayClock::seconds()<timeout) {
        if (const auto* e=STEAMSHIM_pump()) {
            if (e->type==SHIMEVENT_BYE) break;
            if (e->type==SHIMEVENT_GET_GAME_INFO) {
                const auto& path=e->game_info.install_folder_path;
                // Compare actual directories, allowing case differences and
                // Steam libraries on a different drive. Decline unrelated apps.
                try {
                    std::error_code ec;
                    campaign.linked=e->okay && !path.empty() &&
                        std::filesystem::equivalent(std::filesystem::u8path(path),
                                                    std::filesystem::u8path(directory),ec) && !ec;
                    if (campaign.linked) original_dir=path;
                } catch (const std::exception&) { campaign.linked=false; }
                break;
            }
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(4));
    }
    read_goals();
}
void set_steam_tracking(bool selected)
{
    if (prefs.steam_goals==selected) return;
    prefs.steam_goals=selected;
    campaign.switch_tracking(selected);
    if (selected) read_goals();
    else {
        campaign.known=campaign.earned=0;
    }
}
void poll_steam()
{
    if (!attached || !campaign.linked) return;
    const double now=DisplayClock::seconds();
    if (now<next_poll) return;
    next_poll=now+(prefs.steam_goals ? .025 : .10);
    receive_goals();
    if (prefs.steam_goals && campaign.known!=edition->all() && now>=refresh_at) read_goals();
}
void close_steam()
{
    if (!attached) return;
    const double timeout=DisplayClock::seconds()+1.0;
    while ((campaign.dirty || campaign.storing) && campaign.linked && DisplayClock::seconds()<timeout) {
        receive_goals();
        std::this_thread::sleep_for(std::chrono::milliseconds(10));
    }
    STEAMSHIM_deinit();
    attached=false;
    campaign={};
}
} // namespace ba
