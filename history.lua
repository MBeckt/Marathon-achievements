-- SPDX-License-Identifier: GPL-3.0-or-later
-- Inserted inside the private campaign Lua state, before the original
-- init and event functions. The compiler supplies GAME and MAP_OK.
local GAME = @GAME@
local last_window, active_before
local observation, events_only=0,false
local immediate={@IMMEDIATE@}
-- A restored player may already be standing in a secret. Wait for an
-- actual new entry. Reading the save alone must never earn the discovery.
local block_region=false
local function in_secret()
   if GAME==3 and Level.index==10 then
      return Players[0].teleporting and Players[0].polygon.index==63
   end
   if GAME~=2 then return false end
   local p=Players[0]
   local index=p.monster.polygon.index
   return (Level.index==5 and index==256) or (Level.index==9 and index==14)
       or (Level.index==13 and index==146 and p.x > -8.0)
end
local function new_entry()
   if block_region and not in_secret() then block_region=false end
   return not block_region
end
local function current_challenge()
   if GAME==1 and Level.index==13 then return "ACH_LAWFUL_GOOD" end
   if GAME==2 and Level.index==5 then return "ACH_VID_BUOY" end
   if GAME==2 and Level.index==13 then return "ACH_SURFS_UP" end
   if GAME==3 and Level.index==19 then return "ACH_CONVERTED_PRIEST" end
   return ""
end

local function lose_history()
   -- A start-dependent callback may already be installed on the loaded
   -- level. Changing its counters alone cannot disarm every such callback.
   events_only=true
   Game._initial_level, Game._partial, Game._ma_deck = -1, Level.index, nil
   local p=Players[0]
   if GAME==1 and Level.index==13 then p._took_grenade_damage=true end
   if GAME==2 then
      if Level.index==5 then p._fusion_pistols=-1 end
      if Level.index==13 then Level._surfs_up_over=true end
   end
   if GAME==3 then
      if Level.index==19 then p._accivi_over=true end
      if Level.index==9 then p._doors_cycled={} end
      if Level.index==16 then p._terminals_read={} end
   end
end

local function observe()
   local steam,pc,window=ba_campaign()
   local active=not not (steam or pc)
   if window~=last_window or active~=active_before then
      observation=observation+1
      if GAME==1 then local_player._ticks_flying=0 end
      if last_window~=nil and active then block_region=in_secret() end
      -- Discard partial, cumulative events if observation was interrupted.
      -- PC medals keep independent evidence for a continuous PC run.
      if last_window and (not pc or not active_before) then
         lose_history()
      end
      if GAME==3 and last_window and steam then
         if Level.index==9 then Players[0]._doors_cycled={} end
         if Level.index==16 then Players[0]._terminals_read={} end
      end
      last_window=window
   end
   if not active and active_before~=false then lose_history() end
   active_before=active
   if Game._ba_tracked~=steam then Game._ba_tracked=steam end
   return active
end

function got_achievement(key)
   if observe() and (not events_only or immediate[key]) then set_achievement(key) end
end

local function boot(restored)
   if Game.replay or not (@MAP_OK@) then return false end
   local fresh=not restored and Game.ticks==0
   local found=false
   if fresh then
      Game._initial_level=Level.index
      Game._min_difficulty=Game.difficulty
      Game._partial=nil
   else
      if restored then found=Game.restore_saved() else found=Game.restore_passed() end
      if found and Game._ma_edition and Game._ma_edition~=GAME then found=false end
      if not found or type(Game._initial_level)~="number" or
         Game._partial~=nil or not Game._min_difficulty or
         (type(Game._min_difficulty)~="userdata" and type(Game._min_difficulty)~="table" and
          type(Game._min_difficulty)~="string") or
         type(Game._min_difficulty.index)~="number" then
         Game._initial_level,Game._min_difficulty,Game._partial=-1,Game.difficulty,Level.index
      end
   end
   if Game.difficulty.index<Game._min_difficulty.index then
      Game._min_difficulty=Game.difficulty
   end
   local p=Players[0]
   if not p then return false end
   if GAME==1 then local_player=p end
   block_region=restored and in_secret()
   local clean=true
   local key=current_challenge()
   if key=="ACH_LAWFUL_GOOD" then
      p._took_grenade_damage=restored and (not found or p._took_grenade_damage~=false)
      clean=not p._took_grenade_damage
   elseif key=="ACH_VID_BUOY" then
      if restored and (not found or type(p._fusion_pistols)~="number") then p._fusion_pistols=-1 end
      clean=p._fusion_pistols~=-1
   elseif key=="ACH_SURFS_UP" then
      if restored and (not found or Game._ma_deck~=Level.index) then Level._surfs_up_over=true end
      clean=not Level._surfs_up_over
   elseif key=="ACH_CONVERTED_PRIEST" then
      if restored and (not found or Game._ma_deck~=Level.index) then p._accivi_over=true end
      clean=not p._accivi_over
   end
   if GAME==3 and not found then p._doors_cycled=nil p._terminals_read=nil end
   Game._ma_edition=GAME
   Game._ma_deck=clean and Level.index or nil
   ba_campaign(Game._initial_level,clean,Game._min_difficulty=="total carnage",key)
   observe()
   return true
end
