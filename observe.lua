-- Guard the original handlers, including level-specific ones assigned by
-- init. Resolve the current handler on activation. The originals deliberately
-- remove themselves after completion, so never call a captured stale event.
local start=Triggers.init
local function guarded(callback)
   return function(...)
      if observe() then return callback(...) end
   end
end
function Triggers.init(restored)
   start(restored)
   if not Triggers.init then return end
   for k,fn in pairs(Triggers) do
      if k~="init" and k~="idle" then Triggers[k]=guarded(fn) end
   end
   local step=Triggers.idle
   Triggers.idle=function(...)
      if observe() and step then return step(...) end
   end
   -- An original handler can set Triggers.idle=nil. Keep observing menu
   -- changes and saves even then, without rearming a completed challenge.
   Triggers.postidle=observe
end
