local root=arg[1]
local checks=0
local function eq(actual,expected,label)
 assert(actual==expected,label..': expected '..tostring(expected)..', got '..tostring(actual))
 checks=checks+1
end
local shift=false
local faults=0
local NS={RuntimeGuard={}}
function NS.RuntimeGuard.Run(_,callback,...)
 local values={pcall(callback,...)}
 if not values[1] then faults=faults+1;return false,'api-error' end
 return true,table.unpack(values,2)
end
function NS.RuntimeGuard.IsReadable(value,kind) return kind==nil or type(value)==kind end
local env=setmetatable({CreateFrame=function() error('import must not create frames') end,
 GetTime=function() error('import must not query host') end,
 C_Timer={After=function() error('import must not schedule work') end},
 ForeverPulseDB=setmetatable({},{__newindex=function() error('import must not persist') end}),
 IsShiftKeyDown=function() return shift end},{__index=_G})
assert(loadfile(root..'/UIPresentation.lua','t',env))('ForeverPulse',NS)
local P=NS.UIPresentation
eq(type(P),'table','actual module imports without host side effects')
local heading,explanation=P.StatusText({cadence={castCount=0}})
eq(heading,'No active fight','friendly no-fight heading')
eq(explanation,'Enter solo combat to record casts.','friendly empty guidance')
heading,explanation=P.StatusText({state='paused',cadence={sessionId='fp-1-1',state='ready',castCount=3,castsPerMinute=18,partial=false}})
eq(heading,'This fight: 3 casts | 18.0/min','full fight rate presentation')
eq(explanation,'Casts recorded; mana unavailable on this client.','cast-only explanation does not claim stopped tracking')
eq(P.ResourceText(0,'unavailable'),'Unavailable','unavailable never becomes zero')
eq(P.ResourceText(99,'legacy'),'Unavailable','legacy never becomes complete coverage')
eq(P.ResourceText(nil,'partial'),'Unavailable','missing partial amount remains unknown')
eq(P.ResourceText(0,'complete','s'),'0.0s','complete zero remains real')
eq(P.ResourceText(20,'partial'),'Observed only: 20.0','partial subtotal explicitly qualified')
local trap=setmetatable({},{__tostring=function() error('never convert unknown data') end})
eq(P.ResourceText(trap,'unavailable'),'Unavailable','unavailable value never converted')
eq(P.ResourceText(trap,'complete'),'Unavailable','unexpected nonnumeric value never converted')
local inputs={}
for i=1,3 do
 local input={scripts={},focused=false}
 function input:SetScript(name,callback) self.scripts[name]=callback end
 function input:SetFocus() self.focused=true end
 function input:ClearFocus() self.focused=false end
 inputs[i]=input
end
local saves,restored=0,0
local clear=P.BindThresholdKeys(inputs,{save=function() saves=saves+1 end,restoreField=function(index) restored=index end})
inputs[1].scripts.OnTabPressed();eq(inputs[2].focused,true,'Tab forward uses next binding')
inputs[2].scripts.OnTabPressed();eq(inputs[3].focused,true,'Tab forward reaches last')
inputs[3].scripts.OnTabPressed();eq(inputs[1].focused,true,'Tab wraps')
shift=true;inputs[1].scripts.OnTabPressed();shift=false;eq(inputs[3].focused,true,'Shift Tab wraps backward')
inputs[2].scripts.OnEnterPressed();eq(saves,1,'Enter invokes one shared save callback')
inputs[3].scripts.OnEscapePressed();eq(restored,3,'Escape retains exact closure field index')
eq(inputs[3].focused,false,'Escape clears own focus')
clear();eq(inputs[1].focused or inputs[2].focused or inputs[3].focused,false,'release clears all focus')
inputs[1].ClearFocus=false
clear();eq(faults,1,'optional focus helper failure is contained and diagnosed')
eq(inputs[2].focused,false,'optional failure does not stop unrelated focus release')
print('PASS '..checks..' isolated presentation/keyboard assertions; actual module, no native accessibility qualification.')
