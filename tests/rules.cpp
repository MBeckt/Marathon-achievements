// SPDX-License-Identifier: GPL-3.0-or-later
// Build with the in-tree Lua interpreter. This program contains no Steam code.
#include <cstdio>
extern "C" {
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
}
#include "../catalog.hpp"
static const char* scripts[]={
#include "m1_achievements.lua"
,
#include "m2_achievements.lua"
,
#include "inf_achievements.lua"
};
int main(int argc,char** argv) {
    if (argc!=2) return 2;
    lua_State* L=luaL_newstate();
    if (!L) return 3;
    luaL_openlibs(L);
    lua_newtable(L);
    for (int i=0;i<3;++i) {
        lua_newtable(L);
        lua_pushstring(L,scripts[i]);
        lua_setfield(L,-2,"script");
        lua_pushnumber(L,ba::games[i].checksum);
        lua_setfield(L,-2,"map");
        lua_newtable(L);
        for(unsigned j=0;j<ba::games[i].count;++j) {
            lua_pushstring(L,ba::games[i].goals[j].key);
            lua_rawseti(L,-2,j+1);
        }
        lua_setfield(L,-2,"keys");
        lua_rawseti(L,-2,i+1);
    }
    lua_setglobal(L,"catalog");
    const int status=luaL_dofile(L,argv[1]);
    if (status!=LUA_OK) std::fprintf(stderr,"%s\n",lua_tostring(L,-1));
    lua_close(L);
    return status==LUA_OK?0:1;
}
