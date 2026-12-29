// SPDX-License-Identifier: GPL-3.0-or-later
// This table describes the bundled, private Lua rules. It does not decide
// whether a gameplay event happened. Keep the 1.0 M1 bit order for upgrades.
#pragma once
#include <cstdint>
#include <string>
#include <cstddef>
namespace ba {
enum class GameId { other, marathon, durandal, infinity };
enum class Need { event, start, deck, carnage, vidmaster };
struct Goal { const char *key, *name, *goal; Need need; };
inline constexpr Goal marathon[]={
    {"ACH_BIGGER_GUN", "RIFLEMAN", "Reach level 2 from Arrival and get the rifle", Need::start},
    {"ACH_INFAMOUS", "LOST MAIL", "Read the hidden log in Never Burn Money", Need::event},
    {"ACH_DEFEND_SQUISH", "FLATLINE", "Get crushed in Defend THIS!", Need::event},
    {"ACH_WARN_EARTH", "RELAY", "Warn Earth after starting on Arrival", Need::start},
    {"ACH_LAWFUL_GOOD", "CLEAN RUN", "Clear Colony Ship without a grenade hit", Need::deck},
    {"ACH_LAVA", "FURNACE", "Die in the lava on Habe Quiddam", Need::event},
    {"ACH_ALIEN_SHIP", "BOARDER", "Board the alien ship from an Arrival start", Need::start},
    {"ACH_PFHOR_CYBORG", "LIBERATOR", "Kill the Pfhor cyborg from an Arrival start", Need::start},
    {"ACH_SLAP_FIGHT", "BARE KNUCKLE", "Kill a Hulk with the original fist", Need::event},
    {"ACH_FLY", "HANG TIME", "Stay airborne for seven seconds", Need::event},
    {"ACH_VICTORY", "SURVIVOR", "Finish the campaign from Arrival", Need::start},
    {"ACH_TOTAL_VICTORY", "TOTAL CARNAGE", "Do it all on Total Carnage", Need::carnage},
};
inline constexpr Goal durandal[]={
    {"ACH_CHIPS", "UPLINK", "Finish Waterloo and throw the tag switch", Need::event},
    {"ACH_SPHT_TALK", "CONTACT", "Read the S'pht log on level 5", Need::event},
    {"ACH_EVERYWHERE", "DETOUR", "Find the hidden area in We're Everywhere", Need::event},
    {"ACH_VID_BUOY", "VID BUOY", "Level 6 terminal with no new fusion gun", Need::deck},
    {"ACH_CITADEL", "CITADEL", "Reach the citadel from a Waterloo start", Need::start},
    {"ACH_SURFS_UP", "SURF'S UP", "Level 14 crossing without shots or lifts", Need::deck},
    {"ACH_DURANDAL", "DURANDAL", "Hit the last switch in Begging for Mercy", Need::start},
    {"ACH_THOTH", "THOTH", "Finish Kill Your Television and report in", Need::start},
    {"ACH_HIGH_ENERGY", "HIGH ENERGY", "Finish a boss Hunter with a fusion blast", Need::event},
    {"ACH_OATH", "OATH", "Trigger the oath light on the final deck", Need::event},
    {"ACH_VICTORY", "SURVIVOR", "Finish Durandal from Waterloo", Need::start},
    {"ACH_TOTAL_VICTORY", "TOTAL CARNAGE", "Do it all on Total Carnage", Need::carnage},
};
inline constexpr Goal infinity[]={
    {"ACH_INSTIGATION", "INSTIGATION", "Read the first log in Rise Robot Rise", Need::start},
    {"ACH_FILM_BUFF", "FILM BUFF", "Carry shotgun and SMG on Poor Yorick", Need::event},
    {"ACH_DREAM_MONSTER", "NIGHTMARE", "Rocket a major Defender in the dream", Need::event},
    {"ACH_ACME", "ACME", "Hit the last switch in Acme Station", Need::start},
    {"ACH_THING_WHAT_KICKS", "BOTH DOORS", "Cycle both doors in Thing What Kicks", Need::event},
    {"ACH_CYCLICAL", "CYCLICAL", "Use the hidden exit in Electric Sheep 2", Need::event},
    {"ACH_NAW_MAN", "NAW MAN", "Trigger the lift in Naw Man He's Close", Need::start},
    {"ACH_PATHS", "PATHS", "Read seven logs in Eat the Path", Need::event},
    {"ACH_BY_COMMITTEE", "COMMITTEE", "Hit the final switch in By Committee", Need::start},
    {"ACH_CONVERTED_PRIEST", "CONVERSION", "Open the alternate path in the church", Need::deck},
    {"ACH_VICTORY", "SURVIVOR", "Finish Infinity from Ne Cede Malis", Need::start},
    {"ACH_TOTAL_VICTORY", "TOTAL CARNAGE", "Do it all on Total Carnage", Need::carnage},
    {"ACH_VIDMASTER", "VIDMASTER", "Beat the challenge on Total Carnage", Need::vidmaster},
};
struct Edition {
    GameId id;
    const char *app, *scenario, *title, *map;
    uint32_t checksum, alternate, physics;
    const Goal *goals;
    unsigned count;
    bool accepts(uint32_t map_crc) const {
        return map_crc && (checksum==map_crc || alternate==map_crc);
    }
    bool physics_ok(uint32_t value) const {
        // Infinity supplies physics in its levels. Match Aleph One's check.
        return id!=GameId::other && (!physics || value==physics);
    }
    uint32_t all() const { return (1u<<count)-1u; }
    uint32_t mask(Need which) const {
        uint32_t bits=0;
        for (unsigned i=0;i<count;++i) if (goals[i].need==which) bits|=1u<<i;
        return bits;
    }
    uint32_t bit(const std::string& key) const {
        for (unsigned i=0;i<count;++i) if (key==goals[i].key) return 1u<<i;
        return 0;
    }
    uint32_t permit(int origin, bool seen, bool hard) const {
        uint32_t bits=mask(Need::event);
        if (seen) bits|=mask(Need::deck);
        if (origin==0) bits|=mask(Need::start);
        if (origin==0 && hard) bits|=mask(Need::carnage);
        if ((origin==0 || origin==30) && hard) bits|=mask(Need::vidmaster);
        return bits;
    }
};
inline constexpr Edition games[]={
    {GameId::marathon,"2398450","Marathon 1.2","MARATHON","Map.scen",
     0x03c9,0,0x5bc77666,marathon,12},
    {GameId::durandal,"2398490","Marathon 2","MARATHON 2","Map.sceA",
     0x2d71ccb4,0x5e0ba590,0x91d72dab,durandal,12},
    {GameId::infinity,"2398520","Marathon Infinity","MARATHON INFINITY","Map.sceA",
     0xa80e94b1,0,0,infinity,13}
};
inline constexpr Edition other{GameId::other,"","","CUSTOM SCENARIO","",0,0,0,nullptr,0};
inline const Edition* edition=&other;
inline const Edition& identify(const std::string& scenario) {
    for (const auto& game:games) if (scenario==game.scenario) return game;
    return other;
}
inline bool correct_context(const Edition& game,const std::string& app,const std::string& detected) {
    return game.id!=GameId::other && app==game.app && detected==game.app;
}
static_assert(sizeof(marathon)/sizeof(Goal)==12 && sizeof(durandal)/sizeof(Goal)==12 &&
              sizeof(infinity)/sizeof(Goal)==13,"Check Lua keys before changing the catalog.");
} // namespace ba
