-- SPDX-License-Identifier: GPL-3.0-or-later
-- Only single-event handlers may wake up when observation restarts.
-- A retired level challenge (including a failed one) stays retired.
local start=Triggers.init
local function repeatable(key,fn)
   if GAME==1 then
      return fn==nbm_terminal_enter or fn==dt_player_damaged or fn==hq_player_damaged
   elseif GAME==2 then
      return key=="monster_damaged" or fn==catym_terminal_enter or fn==we_idle
         or fn==ww_tag_switch or fn==arlts_light_activated
   else
      return fn==py_got_item or fn==wamid_monster_killed or fn==twk_platform_activated
         or fn==etp_terminal_enter or fn==es2_idle
   end
end
local function guarded(key,fn)
   local renewable=repeatable(key,fn)
   local completed
   local function handle(...)
      if not observe() or observation==completed then return end
      fn(...)
      if renewable and not Triggers[key] then
         -- The stock script removes this one-shot callback. Keep it dormant
         -- until the next tracking window. No old event is ever replayed.
         completed=observation
         Triggers[key]=handle
      end
   end
   return handle
end
function Triggers.init(restored)
   start(restored)
   if not Triggers.init then return end
   for k,fn in pairs(Triggers) do
      if k~="init" then Triggers[k]=guarded(k,fn) end
   end
   if not Triggers.idle then Triggers.idle=observe end
   Triggers.postidle=observe
end
