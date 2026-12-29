// SPDX-License-Identifier: GPL-3.0-or-later
// Permission for the engine's private trilogy rule scripts. Never import badges or
// issue awards when loading a profile. Game history lives in the goal state.
#pragma once
#include "catalog.hpp"
#include <cstdint>
#include <string>

namespace ba {
// Aleph One may recover an orphaned save by selecting the default map.
// Keep the original parent on re-save. Restoring or reverting a verified
// checkpoint or starting a new game clears this quarantine.
struct SaveParent {
    bool missing=false;
    uint32_t original=0;
    void restore(uint32_t parent,bool found) { missing=!found; original=parent; }
    uint32_t for_save(uint32_t active) const { return missing ? original : active; }
};
inline SaveParent save_parent;
enum class Run { none, waiting, active, other_map, physics, scripts, console, stopped, events };
struct Campaign {
    Run run=Run::none;
    bool linked=false;
    bool failed=false;
    // Masks are scoped to the engine's installed scenario. Changing Steam
    // tracking in play never promotes a partial run to a complete start.
    uint32_t deck=0;
    bool joinable=false;
    uint32_t allowed=0, epoch=0;
    uint32_t known=0, earned=0;
    // A normal completion on Total Carnage can yield two goals together.
    // Combine their stores and never report a read-back as a new event.
    uint32_t dirty=0, storing=0;
    void observed(uint32_t bit,bool complete) {
        known|=bit;
        if (complete) earned|=bit;
        else earned&=~bit;
    }
    bool earned_now(uint32_t bit,bool opt_in) {
        if (!eligible(opt_in) || !bit || (bit&(bit-1)) || !(bit&allowed) ||
            ((earned|dirty|storing)&bit)) return false;
        dirty|=bit;
        return true;
    }
    bool begin_store() {
        if (!linked || storing || !dirty) return false;
        storing=dirty;
        dirty=0;
        return true;
    }
    void stored(bool ok) {
        if (!storing) return;
        if (!ok) failed=true;
        // Only the subsequent read-back may put a + in the Steam column.
        known&=~storing;
        storing=0;
    }
    void begin(bool opt_in, bool solo, bool stock, bool physics, bool supported) {
        ++epoch;
        allowed=0;
        deck=edition->mask(Need::deck);
        joinable=linked && solo && stock && physics && supported;
        run=Run::none;
        if (!linked) return;
        if (!solo || !stock) run=Run::other_map;
        else if (!physics) run=Run::physics;
        else if (!supported) run=Run::scripts;
        else if (opt_in) run=Run::waiting;
    }
    bool confirm(int origin,bool clean,bool hard,uint32_t current_deck) {
        if (linked && joinable && run==Run::waiting) {
            const bool full=origin==0 ||
                (edition->id==GameId::infinity && origin==30 && hard);
            run=full ? Run::active : Run::events;
            // Only the current level's challenge can have been failed here.
            deck=edition->mask(Need::deck)&current_deck;
            allowed=edition->permit(origin,true,hard);
            if (!clean) allowed&=~deck;
        }
        return eligible(true);
    }
    void switch_tracking(bool on) {
        ++epoch;
        if (!joinable || !linked) return;
        // Live opt-in starts a new observation window.
        allowed=on ? edition->mask(Need::event) : 0;
        run=on ? Run::events : Run::stopped;
    }
    void stop() {
        joinable=false;
        allowed=0;
        if (run==Run::active || run==Run::events || run==Run::waiting) run=Run::stopped;
    }
    bool eligible(bool opt_in) const {
        return opt_in && linked && joinable && (run==Run::active || run==Run::events);
    }
    bool restricted(uint32_t bit) const {
        return eligible(true) && (bit&allowed)==0;
    }
    const char* status(bool opt_in, bool in_game) const {
        if (!linked) return "For Steam, use the copied launch option.";
        if (!opt_in) return "Steam connected. Achievement tracking is off.";
        if (failed) return "Steam could not confirm an award. Check Steam.";
        if (!in_game) return "Steam ready. Start a game or load any campaign save.";
        switch (run) {
            case Run::active: return "Steam achievements active for this run.";
            case Run::events: return "Steam tracking new events. See Campaign Goals.";
            case Run::physics: return "Steam paused. Use the original physics.";
            case Run::other_map: return "Steam needs the original solo campaign.";
            case Run::scripts: return "Steam needs the active achievements plug-in.";
            case Run::console: return "Steam disabled by a console command.";
            case Run::waiting: return "Reading campaign history...";
            default: return "Load a save or start a game for Steam tracking.";
        }
    }
};
inline Campaign campaign;
bool genuine_map();
void connect_steam(const std::string& directory);
void poll_steam();
void close_steam();
void set_steam_tracking(bool selected);
uint32_t goal_bit(const std::string& key);
const char* goal_key(unsigned i);
}
