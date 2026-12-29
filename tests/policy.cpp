// SPDX-License-Identifier: GPL-3.0-or-later
#include "../ba_campaign.hpp"
#include <cassert>
#include <cstdio>
#include <set>
using namespace ba;
int main() {
    unsigned checks=0;
    auto check=[&](bool pass) { ++checks; assert(pass); };
    ba::SaveParent parent;
    check(!parent.missing && parent.for_save(969)==969);
    parent.restore(828123,false);
    check(parent.missing && parent.for_save(969)==828123);
    parent.restore(parent.for_save(969),false);
    check(parent.missing && parent.for_save(969)==828123);
    parent.restore(969,true);
    check(!parent.missing && parent.for_save(969)==969);
    parent.restore(0,false);
    check(parent.missing && parent.for_save(969)==0);
    parent={};
    check(!parent.missing && parent.for_save(969)==969);
    check(identify("Custom").count==0 && !correct_context(other,"",""));
    check(!other.accepts(0) && !other.physics_ok(0));
    for (const auto& spec:games) {
        edition=&identify(spec.scenario);
        check(edition==&spec);
        check(edition->accepts(spec.checksum));
        check(edition->physics_ok(spec.physics));
        check(!edition->bit("") && !edition->bit("ACH_NOT_A_KEY"));
        for (const auto& peer:games) {
            const bool same=&peer==edition;
            check(correct_context(spec,spec.app,peer.app)==same);
            check(correct_context(spec,peer.app,spec.app)==same);
            check(spec.accepts(peer.checksum)==same);
            check(spec.physics_ok(peer.physics)==(same || spec.id==GameId::infinity));
        }
        std::set<std::string> ids;
        for (unsigned i=0;i<spec.count;++i) {
            const auto& goal=spec.goals[i];
            check(ids.insert(goal.key).second && spec.bit(goal.key)==(1u<<i));
        }
        // Check the entire gate including replay/multiplayer (solo false),
        // disabled plug-in, map/context mismatch, opt-in and altered physics.
        for (int flags=0;flags<64;++flags) {
            Campaign c;
            c.linked=(flags&1);
            c.begin(flags&2,flags&4,flags&8,flags&16,flags&32);
            check(!c.eligible(true));
            check(c.confirm(0,true,true,0)==(flags==63));
            check(c.allowed==(flags==63?spec.all():0));
            check(!c.eligible(false));
            c.stop();check(!c.eligible(true));
        }
        for (int origin:{-1,0,1,30}) for(bool hard:{false,true}) {
            Campaign c;
            c.linked=true;
            c.begin(true,true,true,true,true);
            check(c.confirm(origin,false,hard,spec.mask(Need::deck)));
            for (unsigned i=0;i<spec.count;++i) {
                const Goal& goal=spec.goals[i];
                const auto bit=spec.bit(goal.key);
                bool expected=goal.need==Need::event ||
                    (goal.need==Need::start && origin==0) ||
                    (goal.need==Need::carnage && origin==0 && hard) ||
                    (goal.need==Need::vidmaster && (origin==0 || origin==30) && hard);
                check(c.restricted(bit)==!expected);
                check(!c.earned_now(bit,false));
                check(c.earned_now(bit,true)==expected);
                check(!c.earned_now(bit,true));
            }
            check(!c.earned_now(0,true) && !c.earned_now(3,true));
            check(c.begin_store() && !c.begin_store());
            check(!c.earned);
            c.stored(true);
            check(!c.earned && !c.failed);
            c.observed(2,true);check(c.earned==2 && c.known==2);
            check(!c.earned_now(2,true));
            c.switch_tracking(false);check(!c.allowed);
            c.switch_tracking(true);check(c.allowed==spec.mask(Need::event));
            c.stop();c.switch_tracking(true);check(!c.eligible(true));
        }
    }
    check(games[1].accepts(0x5e0ba590));
    check(games[2].permit(30,true,true)==(games[2].mask(Need::event)|games[2].mask(Need::deck)|games[2].bit("ACH_VIDMASTER")));
    std::printf("PASS %u policy checks across three games\n",checks);
}
