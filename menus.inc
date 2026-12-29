// SPDX-License-Identifier: GPL-3.0-or-later
// Settings, private campaign scores, and local scenario events.
#include <set>
#include <array>
#include <filesystem>
#include <algorithm>
#include "Scenario.h"

namespace {
std::vector<ba::Challenge> active_challenges;
std::set<std::string> completed;
bool write_failed=false;
FileSpecifier goals_file(bool legacy=false)
{
    FileSpecifier file;
    file.SetToPreferencesDir();
    std::string name=getcstr(temporary,strFILENAMES,filenamePREFERENCES);
    if (shell_options.editor) name+=" Editor";
    // Total conversions often keep their parent game's preferences name.
    // They may share the scenario ledger, never overwrite a stock board.
    const bool separate=!legacy && ba::edition->id==ba::GameId::other;
    file+=name+(separate?" - Scenario Goals.xml":" - Campaign Goals.xml");
    return file;
}
std::string award_key(const ba::Challenge& c)
{
    auto* scenario=Scenario::instance();
    const std::string id=scenario->GetID().empty()?scenario->GetName():scenario->GetID();
    return id+"/"+std::to_string(ba::checksum)+"/"+c.id+"/"+c.event+"/"+
        std::to_string(c.level)+"/"+std::to_string(c.target);
}
void ba_save_keys()
{
    try {
        InfoTree tree,root;
        root.put_attr("version",2);
        root.put_attr("game",std::string(ba::edition->app));
        root.put_attr("steam",ba::prefs.steam_goals);
        root.put_attr("medals",ba::prefs.medals);
        root.put_attr("challenges",ba::prefs.challenges);
        root.put_attr("earned",int(ba::medals));
        for (const auto& id:completed) {
            InfoTree item;
            item.put_attr("key",id);
            root.add_child("earned_goal",item);
        }
        tree.put_child("campaign_goals",root);
        auto file=goals_file();
        tree.save_xml(file);
        write_failed=false;
    } catch (...) {
        write_failed=true;
        logWarning("Could not store campaign goal preferences");
    }
}
}
bool ba::has_plugin()
{
    auto* list=Plugins::instance();
    list->find_solo_lua(); // Validates overrides in both menu and play modes.
    for (const auto& p:*list)
        if (p.valid() && p.campaign_goals=="trilogy-2") return true;
    return false;
}
void ba::read_tracking()
{
    auto file=goals_file();
    if (!file.Exists() && edition->id==GameId::other) file=goals_file(true);
    if (!file.Exists()) return;
    try {
        auto doc=InfoTree::load_xml(file);
        InfoTree root=doc.get_child("campaign_goals");
        int version=0,earned=0;
        bool steam=false;
        root.read_attr("version",version);
        if (version==2) {
            std::string id;
            if (!root.read_attr("game",id) || id!=edition->app) return;
        } else if (version!=1 || edition->id!=GameId::marathon) return;
        root.read_attr("steam",steam);
        root.read_attr("medals",prefs.medals);
        root.read_attr("challenges",prefs.challenges);
        root.read_attr("earned",earned);
        medals=uint32_t(earned)&edition->all();
        for (const auto& entry:root.children_named("earned_goal")) {
            std::string id;
            if (entry.read_attr("key",id) && !id.empty() && id.size()<=128) completed.insert(id);
        }
        if (has_plugin()) set_steam_tracking(steam);
    } catch (...) { logWarning("Could not read campaign goal preferences"); }
}
void ba::activate(bool solo, bool supported, bool standard)
{
    live=solo && supported;
    enabled=live && standard;
    custom=live && !standard;
    checksum=live ? get_current_map_checksum() : 0;
    active_challenges.clear();
    if (!custom) return;
    std::vector<Challenge> defaults, authored;
    for (const auto& p:*Plugins::instance()) {
        if (!p.valid()) continue;
        for (const auto& goal:p.challenges) {
            if (goal.map==checksum && goal.map!=0) authored.push_back(goal);
            else if (!goal.map && p.campaign_goals=="trilogy-2") defaults.push_back(goal);
        }
    }
    std::set<std::string> ids;
    for (const auto& goal:authored.empty()?defaults:authored)
        if (ids.insert(goal.id).second && active_challenges.size()<10)
            active_challenges.push_back(goal);
}
void ba::finish()
{
    campaign.stop();
    custom=live=enabled=false;
}
void ba::local_event(const std::string& event,int value,int level)
{
    if (!custom || !prefs.challenges || campaign.run==Run::console) return;
    for (const auto& c:active_challenges) {
        if (c.event!=event || (c.level>=0 && level!=c.level) || value<c.target) continue;
        if (completed.insert(award_key(c)).second) {
            ba_save_keys();
            screen_printf("Local goal   /   %s",c.label.c_str());
        }
    }
}

uint32_t ba::goal_bit(const std::string& id)
{
    return edition->bit(id);
}
const char* ba::goal_key(unsigned i)
{
    return i<edition->count ? edition->goals[i].key : nullptr;
}
void ba::commend(const std::string& id)
{
    if (!enabled || !prefs.medals) return;
    uint32_t mask=1;
    for (unsigned i=0;i<edition->count;++i) {
        const auto& row=edition->goals[i];
        if (id==row.key && !(medals&mask)) {
            medals |= mask;
            ba_save_keys();
            screen_printf("Local medal   /   %s",row.name);
            return;
        }
        mask<<=1;
    }
}
// Dynamic text has a stable rectangle. The original fixed string widget
// only dirties its initial width, which can leave trailing characters.
class BA_Caption final : public w_static_text {
public:
    explicit BA_Caption(const char* sample) : w_static_text(sample) {}
    void show(const char* message) {
        if (strcmp(text,message)!=0) set_text(message);
    }
    void draw(SDL_Surface* surface) const override {
        const int padding=(int(rect.w)-int(text_width(text,font,style)))/2;
        draw_text(surface,text,rect.x+padding,rect.y+font->get_ascent(),
                  get_theme_color(theme_type,DEFAULT_STATE,0),font,style);
    }
};
static void ba_medals(void*)
{
    dialog d;
    auto* box=new vertical_placer;
    const auto& game=*ba::edition;
    const auto title=std::string(game.title)+"   /   GOALS";
    const auto size=std::to_string(game.count);
    box->dual_add(new w_title(title.c_str()),d);
    box->add(new w_spacer,true);
    auto* table=new table_placer(4,get_theme_space(ITEM_WIDGET));
    table->col_flags(2,placeable::kAlignLeft);
    table->col_flags(3,placeable::kAlignLeft);
    for (auto s: {"PC","Steam","Medal","Requirement"})
        table->dual_add(new w_static_text(s,TITLE_WIDGET),d);
    std::vector<BA_Caption*> steam_rows(game.count);
    uint32_t bit=1;
    size_t index=0;
    int earned=0;
    for (unsigned i=0;i<game.count;++i) {
        const auto& row=game.goals[i];
        const bool done=(ba::medals&bit)!=0;
        if (done) ++earned;
        steam_rows[index]=new BA_Caption("+");
        table->dual_add(new w_static_text(done ? "+" : "-",done ? TITLE_WIDGET : LABEL_WIDGET),d);
        table->dual_add(steam_rows[index++],d);
        table->dual_add(new w_static_text(row.name,done ? TITLE_WIDGET : LABEL_WIDGET),d);
        table->dual_add(new w_static_text(row.goal),d);
        bit<<=1;
    }
    box->add(table,true);
    box->add(new w_spacer,true);
    auto* score=new BA_Caption("PC 12 / 12      Steam 12 / 12      ? unavailable");
    box->dual_add(score,d);
    box->dual_add(new w_static_text("+ earned   - missing   x restricted   ? unknown"),d);
    const bool limited=ba::campaign.eligible(ba::prefs.steam_goals) &&
        ba::campaign.allowed!=game.all();
    box->dual_add(new w_static_text(limited ?
        "x needs a start, difficulty or level history." :
        "Local medals never transfer to Steam."),d);
    auto refresh=[&,known=~0u,unlocked=~0u](dialog*) mutable {
        const bool connected=ba::prefs.steam_goals && ba::campaign.linked;
        const uint32_t ready=connected ? ba::campaign.known : 0;
        const uint32_t complete=ready&ba::campaign.earned;
        if (known==ready && unlocked==complete) return;
        known=ready;
        unlocked=complete;
        int count=0;
        for (unsigned i=0;i<steam_rows.size();++i) {
            const uint32_t mask=1u<<i;
            if (complete&mask) ++count;
            steam_rows[i]->show(complete&mask ? "+" : ba::campaign.restricted(mask) ? "x" :
                                !(ready&mask) ? "?" : "-");
        }
        const std::string total=ready==game.all() ? std::to_string(count) : "?";
        score->show(("PC "+std::to_string(earned)+" / "+size+"      Steam "+total+" / "+size).c_str());
    };
    refresh(&d);
    d.set_processing_function(refresh);
    auto* back=new w_button("BACK",dialog_cancel,&d);
    box->dual_add(back,d);
    d.set_widget_placer(box);
    d.activate_widget(back);
    d.run();
}

static void scenario_board(void*)
{
    dialog d;
    auto* box=new vertical_placer;
    box->dual_add(new w_title("SCENARIO GOALS"),d);
    box->add(new w_spacer,true);
    auto* table=new table_placer(2,get_theme_space(ITEM_WIDGET));
    table->col_flags(1,placeable::kAlignLeft);
    int count=0;
    for (const auto& c:active_challenges) {
        const bool done=completed.count(award_key(c))!=0;
        count+=done;
        table->dual_add(new w_static_text(done?"+":"-",done?TITLE_WIDGET:LABEL_WIDGET),d);
        table->dual_add(new w_static_text(c.label.c_str(),LABEL_WIDGET),d);
    }
    if (active_challenges.empty()) box->dual_add(new w_static_text("No goals defined for this campaign."),d);
    box->add(table,true);
    box->add(new w_spacer,true);
    auto summary="Map "+std::to_string(ba::checksum)+"     /     "+std::to_string(count)+
        " of "+std::to_string(active_challenges.size())+" on this PC";
    box->dual_add(new w_static_text(summary.c_str()),d);
    box->dual_add(new w_static_text(ba::prefs.challenges ? "Scenario goals never post to Steam." : "Local scenario tracking is off."),d);
    auto* back=new w_button("BACK",dialog_cancel,&d);
    box->dual_add(back,d);
    d.set_widget_placer(box);
    d.activate_widget(back);
    d.run();
}

static void goal_preferences(void*)
{
    if (!ba::has_plugin()) return;
    dialog d;
    auto* box=new vertical_placer;
    box->dual_add(new w_title("MARATHON ACHIEVEMENTS"),d);
    box->dual_add(new w_static_text(ba::edition->title,TITLE_WIDGET),d);
    box->add(new w_spacer,true);
    static const char* labels[]={"Off","On",nullptr};
    auto* table=new table_placer(2,get_theme_space(ITEM_WIDGET));
    table->col_flags(0,placeable::kAlignRight);
    table->col_flags(1,placeable::kAlignLeft);
    auto toggle=[&](const char* label,bool value) {
        auto* w=new w_toggle(value,labels);
        table->dual_add(w->label(label),d);
        table->dual_add(w,d);
        return w;
    };
    auto* steam=toggle("Steam achievements",ba::prefs.steam_goals);
    auto* pc=toggle("Campaign medals on this PC",ba::prefs.medals);
    auto* custom=toggle("Local scenario goals",ba::prefs.challenges);
    box->add(table,true);
    box->add(new w_spacer,true);
    auto* status=new BA_Caption("Steam ready. Start a game or load any campaign save.");
    box->dual_add(status,d);
    auto refresh=[status,steam](dialog*) {
        bool selected=steam->get_selection()!=0;
        if (write_failed) status->show("Settings could not be saved. Check the log.");
        else if (ba::campaign.run==ba::Run::console && ba::live) status->show("Tracking disabled by a console command.");
        else if (ba::custom) status->show(ba::prefs.challenges ?
            "Custom scenario or physics. Local goals only." : "Local tracking off for this scenario.");
        else if (selected!=ba::prefs.steam_goals && ba::campaign.linked)
            status->show(selected?"Apply to enable tracking for new events.":"Apply to stop Steam tracking.");
        else status->show(ba::campaign.status(selected,ba::live));
    };
    refresh(&d);
    d.set_processing_function(refresh);
    box->dual_add(new w_static_text("Steam needs this game's original solo campaign."),d);
    box->dual_add(new w_static_text("Ctrl + F8 opens this menu during solo play."),d);
    box->add(new w_spacer,true);
    if (ba::custom)
        box->dual_add(new w_button("SCENARIO GOALS",scenario_board,&d),d);
    else if (ba::edition->id!=ba::GameId::other)
        box->dual_add(new w_button("CAMPAIGN GOALS",ba_medals,&d),d);
    auto* row=new horizontal_placer;
    row->dual_add(new w_button("APPLY",dialog_ok,&d),d);
    row->dual_add(new w_button("CANCEL",dialog_cancel,&d),d);
    box->add(new w_spacer,true);
    box->add(row,true);
    d.set_widget_placer(box);
    d.activate_widget(steam);
    if (d.run()==0) {
        ba::prefs.medals=pc->get_selection()!=0;
        const bool track_scenario=custom->get_selection()!=0;
        if (ba::prefs.challenges!=track_scenario) ++ba::challenge_window;
        ba::prefs.challenges=track_scenario;
        ba::set_steam_tracking(steam->get_selection()!=0);
        ba_save_keys();
    }
}

void ba::show_in_game()
{
    goal_preferences(nullptr);
}
