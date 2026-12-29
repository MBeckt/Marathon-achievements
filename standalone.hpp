// SPDX-License-Identifier: GPL-3.0-or-later
// Minimal interfaces shared by the plug-in reader, menu, shell and scorer.
#pragma once
#include "ba_campaign.hpp"
#include <chrono>
#include <string>
#include <vector>

namespace ba {
struct DisplayClock {
    static double seconds() {
        return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count();
    }
};
struct Options { bool medals=false, steam_goals=false, challenges=true; };
inline Options prefs;
inline bool enabled=false, custom=false, live=false;
inline uint32_t medals=0, checksum=0, challenge_window=0;
inline std::string plugin_directory;
inline std::vector<std::string> workshop;
struct Challenge {
    std::string id, event, label;
    int target=1, level=-1;
    uint32_t map=0;
};
bool has_plugin();

void read_tracking();
void activate(bool solo, bool supported, bool standard);
void finish();
void show_in_game();
void commend(const std::string&);
void local_event(const std::string&,int,int);
void query_mods(const std::string&);
}
