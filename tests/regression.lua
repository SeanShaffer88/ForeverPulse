-- Audit-only semantic harness. Runs unchanged Core/Data with mocked APIs.
-- Fengari Lua 5.3 is not a target-client compatibility qualification.
local root = arg[1] or 'C:/Users/Sean Shaffer/Repo/ForeverPulse/ForeverPulse'
local function fresh()
  local t, mana, grouped, combat = 0, 1000, false, true
  local timers, registered, handler = {}, {}, nil
  local NS = {InitUI=function() end, RefreshUI=function() end, ShowUI=function() end}
  local frame = {}
  function frame:RegisterEvent(name) registered[name]=true end
  function frame:SetScript(name, callback) if name=='OnEvent' then handler=callback end end
  local env = setmetatable({
    CreateFrame=function() return frame end,
    GetTime=function() return t end,
    time=function() return 100000+math.floor(t) end,
    IsInGroup=function() return grouped end,
    UnitPower=function() return mana end,
    UnitPowerMax=function() return 1000 end,
    issecretvalue=function() return false end,
    issecrettable=function() return false end,
    UnitName=function() return 'Audit Target' end,
    GetRealZoneText=function() return 'Audit Zone' end,
    GetZoneText=function() return 'Audit Zone' end,
    UnitAffectingCombat=function() return combat end,
    Enum={PowerType={Mana=0}},
    C_Spell={GetSpellPowerCost=function() return {{type=0,cost=100}} end,
      GetSpellName=function() return 'Audit Spell' end},
    C_Timer={After=function(delay,callback) timers[#timers+1]={at=t+delay,callback=callback} end},
    SlashCmdList={},
  },{__index=_G})
  assert(loadfile(root..'/Safety.lua','t',env))('ForeverPulse',NS)
  assert(loadfile(root..'/Data.lua','t',env))('ForeverPulse',NS)
  assert(loadfile(root..'/Analytics.lua','t',env))('ForeverPulse',NS)
  assert(loadfile(root..'/Core.lua','t',env))('ForeverPulse',NS)
  local x={}
  function x:event(name,...) if registered[name] then handler(frame,name,...) end end
  function x:at(now) t=now end
  function x:power(value) mana=value; self:event('UNIT_POWER_UPDATE','player','MANA') end
  function x:cast() self:event('UNIT_SPELLCAST_SUCCEEDED','player','audit-cast',123) end
  function x:join() grouped=true; self:event('GROUP_ROSTER_UPDATE') end
  function x:leave() grouped=false; self:event('GROUP_ROSTER_UPDATE') end
  function x:session() local session,live=NS.GetActiveOrLatestSession();return live and session or nil end
  function x:clear() NS.ResetCurrentSession() end
  function x:start() self:event('PLAYER_REGEN_DISABLED') end
  function x:history() return env.ForeverPulseDB.sessions end
  function x:flush(now)
    table.sort(timers,function(a,b) return a.at<b.at end)
    while timers[1] and timers[1].at<=now do
      local timer=table.remove(timers,1); t=timer.at; timer.callback()
    end
    t=now
  end
  function x:finish(now) t=now; combat=false; self:event('PLAYER_REGEN_ENABLED'); return env.ForeverPulseDB.sessions[1] end
  x:event('PLAYER_LOGIN'); x:event('PLAYER_REGEN_DISABLED')
  return x
end
local checks=0
local function equal(actual, expected, name)
    assert(type(actual)==type(expected) and (type(actual)=='number' and math.abs(actual-expected)<1e-6 or actual==expected),
        name..': expected '..tostring(expected)..', got '..tostring(actual))
    checks=checks+1; print('PASS '..name)
end
if not _G.FOREVERPULSE_UI_ONLY then
local x=fresh(); x:at(1); x:cast(); x:at(1.1); x:power(900); x:at(1.2); x:power(850)
equal(x:finish(2).manaSpent,150,'normal cast-before-power control')
x=fresh(); x:at(1); x:power(900); x:at(1.1); x:cast(); x:at(1.2); x:power(850)
equal(x:finish(2).manaSpent,150,'power-before-cast retains later drain')
x=fresh(); x:at(1); x:power(960); x:flush(1.4)
equal(x:finish(6).fsrSeconds,5,'delayed loss preserves FSR time')
x=fresh(); x:at(1); x:power(960)
equal(x:finish(1.2).fsrSeconds,0.2,'finish before timer retains FSR')
x=fresh(); x:at(1); x:power(980); x:at(1.2); x:power(950); x:flush(1.4)
equal(x:session().manaSpent,20,'first loss deadline independent')
x:flush(1.6);equal(x:session().manaSpent,50,'second loss deadline independent')
equal(x:finish(6.2).fsrSeconds,5.2,'repeated raw losses extend observed FSR')
x=fresh(); x:at(1); x:power(980); x:power(950); x:flush(1.4)
equal(x:finish(2).manaSpent,50,'same timestamp losses counted once')
x=fresh(); x:at(1); x:power(960); x:at(1.1); x:cast(); x:at(1.3); x:power(900)
local s=x:finish(6);equal(s.manaSpent,100,'partial preceding match residual credit');equal(s.fsrSeconds,5,'partial match anchors observed timestamp')
x=fresh(); x:at(1); x:power(960); x:clear(); x:start(); x:flush(1.4)
equal(x:session().manaSpent,0,'stale timer cannot alter replacement session')
x=fresh(); x:at(0.5); x:power(960); x:at(1); x:join(); x:at(2); x:cast(); x:power(800)
equal(x:history()[1].manaSpent,40,'join saves only solo prefix');equal(x:session(),nil,'group events do not restart session')
x:at(3);x:leave();equal(x:session().startedAt,3,'leave group in combat starts fresh baseline');x:at(4);x:cast();x:power(700)
equal(x:finish(5).manaSpent,100,'postgroup baseline excludes grouped mana changes')
x=fresh();x:at(1);x:join();x:finish(2);x:leave();equal(x:session(),nil,'leave after regen-enabled never restarts')

-- Frame mocks exercise actual UI code, not a parallel pagination implementation.
end
local objects={}
local methods={}
local noop=function() end
local editBoxAllowed={GetObjectType=true,SetScript=true,GetFont=true,SetFont=true,SetFontObject=true,
    SetPoint=true,SetSize=true,SetWidth=true,SetHeight=true,GetWidth=true,GetHeight=true,SetMultiLine=true,SetAutoFocus=true,
    SetTextColor=true,GetText=true,SetText=true,HighlightText=true,SetFocus=true,ClearFocus=true,GetRegions=true,GetChildren=true}
local failNextEditBox=false
local function object(kind,parent,name)
    local o={kind=kind,parent=parent,children={},regions={},scripts={},points={},shown=true,fontHeight=12,name=name}
    setmetatable(o,{__index=function(_,key)
        if kind=='EditBox' and key:match('^%u') and not editBoxAllowed[key] then return nil end
        if rawget(o,'template')=='UIPanelButtonTemplate' and (key=='SetBackdrop' or key=='SetBackdropColor' or key=='SetBackdropBorderColor') then return nil end
        return methods[key] or (key:match('^%u') and noop or nil)
    end})
    objects[#objects+1]=o
    if kind=='EditBox' then o.internalFont=object('FontString',o) end
    if parent then table.insert((kind=='FontString' or kind=='Texture') and parent.regions or parent.children,o) end
    return o
end
function methods:GetObjectType() return self.kind end
function methods:SetScript(k,f) self.scripts[k]=f end
function methods:HookScript(k,f) local old=self.scripts[k];self.scripts[k]=function(...) if old then old(...) end;f(...) end end
function methods:SetSize(w,h) self.width=w;self.height=h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:SetPoint(point,a,b,c,d)
    local ref,rp,x,y
    if type(a)=='number' or a==nil then ref=self.parent;rp=point;x=a or 0;y=b or 0
    elseif type(a)=='table' then ref=a;rp=b;x=c or 0;y=d or 0
    else ref=self.parent;rp=a;x=b or 0;y=c or 0 end
    self.points[point]={ref=ref,rp=rp,x=x,y=y}
end
function methods:ClearAllPoints() self.points={} end
function methods:GetWidth()
    if self.width then return self.width end
    local l=self.points.TOPLEFT or self.points.LEFT;local r=self.points.TOPRIGHT or self.points.RIGHT or self.points.BOTTOMRIGHT
    if l and r and l.ref==r.ref then return l.ref:GetWidth()+r.x-l.x end
    return self.parent and self.parent:GetWidth() or 800
end
function methods:GetHeight()
    if self.height then return self.height end
    local top=self.points.TOPLEFT or self.points.TOPRIGHT;local bottom=self.points.BOTTOMRIGHT or self.points.BOTTOMLEFT
    if top and bottom and top.ref==bottom.ref then return top.ref:GetHeight()+top.y-bottom.y end
    return self.parent and self.parent:GetHeight() or 600
end
function methods:CreateFontString() return object('FontString',self) end
function methods:CreateTexture() return object('Texture',self) end
function methods:GetRegions() return table.unpack(self.regions) end
function methods:GetChildren() return table.unpack(self.children) end
function methods:GetFont() return 'audit-font',self.fontHeight,'' end
function methods:SetFont(_,height)
    self.fontHeight=height
    self.fontWrites=(self.fontWrites or 0)+1
    for _,dependent in ipairs(objects) do if dependent.fontObject==self then dependent.fontHeight=height end end
    if self.kind=='EditBox' then self.internalFont.fontHeight=height end
end
function methods:SetFontObject(font)
    self.fontObject=type(font)=='table' and font or nil
    self.fontHeight=self.fontObject and self.fontObject.fontHeight or 12
    if self.kind=='EditBox' then self.internalFont.fontHeight=12 end
end
function methods:SetTextColor()
    if self.failFont then error('injected EditBox text setup failure') end
end
function methods:GetUnboundedStringWidth()
    local text=(self.text or ''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
    return #text*self.fontHeight*0.58
end
function methods:GetStringWidth()
    return math.min(self:GetUnboundedStringWidth(),self.width or math.huge)
end
function methods:SetText(v)
    self.text=tostring(v)
    if self.templateFont then self.templateFont:SetText(v) end
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,true) end
end
function methods:ClearFocus()
    local focused=self.focused;self.focused=false
    if focused and self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function methods:SetFocus()
    for _,other in ipairs(objects) do if other~=self and other.focused then methods.ClearFocus(other) end end
    self.focused=true
    if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
end
function methods:GetText() return self.text or '' end
function methods:SetEnabled(v)
    self.enabled=v
    if self.template=='UIPanelButtonTemplate' then self.templateFont:SetFontObject(v and self.normalFont or self.disabledFont) end
end
function methods:CopyFontObject(font) self.fontHeight=font.fontHeight;self.copiedFrom=font end
function methods:GetFontString() return self.templateFont end
function methods:GetNormalFontObject() return self.normalFont end
function methods:GetHighlightFontObject() return self.highlightFont end
function methods:GetDisabledFontObject() return self.disabledFont end
function methods:SetNormalFontObject(font) self.normalFont=font;self.templateFont:SetFontObject(font) end
function methods:SetHighlightFontObject(font) self.highlightFont=font end
function methods:SetDisabledFontObject(font) self.disabledFont=font end
function methods:SetButtonState(state,locked) self.buttonState=state;self.locked=locked end
function methods:SetBackdrop(backdrop) self.backdrop=backdrop end
function methods:SetResizable(v) self.resizable=v end
function methods:SetResizeBounds(a,b,c,d) self.bounds={a,b,c,d} end
function methods:SetClampedToScreen(v) self.clamped=v end
function methods:SetValue(v) self.value=v;if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end end
function methods:GetThumbTexture() if not self.thumb then self.thumb=object('Texture',self) end;return self.thumb end
function methods:GetFrameLevel() return 1 end
function methods:IsShown() return self.shown end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false;if self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:StartSizing() assert(self.resizable);self.sizing=true end
function methods:StopMovingOrSizing() self.sizing=false end
local nativeSources={object('Font'),object('Font'),object('Font')}
local nativeFontCreations=0
local envShift=false
local uiParent=object('Frame');uiParent:SetSize(1000,700)
local named={}
local env=setmetatable({unpack=table.unpack,UIParent=uiParent,UISpecialFrames={},
    ForeverPulseDB={width=99999,height='bad',exportWidth=-1,exportHeight=99999,point='CENTER',relativePoint='CENTER',xOfs=0,yOfs=0,fontSize=18,sessions={},autoShowAfterCombat=true},
    CreateFrame=function(kind,name,parent,template)
        local o=object(kind,parent,name)
        o.template=template
        if template=='UIPanelButtonTemplate' then
            o.templateFont=object('FontString',o)
            o.normalFont,o.highlightFont,o.disabledFont=nativeSources[1],nativeSources[2],nativeSources[3]
            o.templateFont:SetFontObject(o.normalFont)
            o.scripts.OnEnter=function(self) self.templateFont:SetFontObject(self.highlightFont) end
            o.scripts.OnLeave=function(self) self.templateFont:SetFontObject(self.normalFont) end
        end
        if kind=='EditBox' and failNextEditBox then o.failFont=true;failNextEditBox=false end
        if name then named[name]=o end
        return o
    end,
    GetTime=function() return 0 end,
    IsShiftKeyDown=function() return envShift == true end,
    issecretvalue=function() return false end, issecrettable=function() return false end},{__index=_G})
env._G=env
env.CreateFont=function(name)
    if env[name] then return env[name] end
    nativeFontCreations=nativeFontCreations+1
    local font=object('Font');env[name]=font;return font
end
local NS={GetTrackerStatus=function() return 'READY',{1,1,1} end}
assert(loadfile(root..'/Safety.lua','t',env))('ForeverPulse',NS)
assert(loadfile(root..'/Data.lua','t',env))('ForeverPulse',NS)
assert(loadfile(root..'/Analytics.lua','t',env))('ForeverPulse',NS)
local analysis={state='learning',scope='continuous-solo',reservePercent=20,readinessPercent=80,
 pace={state='learning',reason='insufficient-data',sampleCount=0,windowSeconds=0},
 recovery={state='learning',reason='insufficient-data',sampleCount=0,windowSeconds=0},
 pacing={paidCastCount=0,observedSeconds=0,nearResetGaps=0,partial=true},alerts={},
 cadence={scope='session',state='learning',reason='no-active-session',castCount=0,duration=0,intervalCount=0,partial=false}}
local settings={enabled=true,reservePercent=20,readinessPercent=80,runwaySeconds=15,runwayEnabled=false}
NS.GetAnalysisSnapshot=function() return analysis end
NS.GetAlertSettings=function() local copy={};for k,v in pairs(settings) do copy[k]=v end;return copy end
NS.SetAlertSettings=function(candidate)
 if not candidate.reservePercent or not candidate.readinessPercent or not candidate.runwaySeconds then return false,'invalid-type' end
 if candidate.readinessPercent < candidate.reservePercent+10 then return false,'invalid-order' end
 if candidate.reservePercent%1~=0 or candidate.reservePercent<0 or candidate.reservePercent>90 or candidate.readinessPercent%1~=0 or candidate.readinessPercent>100 or candidate.runwaySeconds%1~=0 or candidate.runwaySeconds<5 or candidate.runwaySeconds>120 then return false,'invalid-range' end
 settings=candidate;return true
end
NS.ExportSessionJSON=function() return '{"format":"ForeverPulseCombatLog","sessions":[]}' end
local current
NS.GetActiveOrLatestSession=function() return current,false end
NS.GetSessionSnapshot=function(index) return env.ForeverPulseDB.sessions[index] end
NS.GetSessionCount=function() return #env.ForeverPulseDB.sessions end
assert(loadfile(root..'/UIPresentation.lua','t',env))('ForeverPulse',NS)
assert(loadfile(root..'/UI.lua','t',env))('ForeverPulse',NS)
NS.InitUI()
local main=env.ForeverPulseMainFrame
main.tabs.spells.scripts.OnClick()
equal(main.resizable,true,'tracker explicitly resizable');equal(main.clamped,true,'tracker screen clamping')
equal(main:GetWidth(),960,'oversized restored width clamped');equal(main:GetHeight(),390,'invalid restored height defaults')
main:SetSize(560,390);main.Layout()
equal(main.visibleRows>=1,true,'minimum window/font18 retains visible row')
equal(main.btnSpellPrev.enabled,false,'empty pager previous disabled');equal(main.btnSpellNext.enabled,false,'empty pager next disabled')
-- Construction failure must propagate without publishing a partial shared export frame.
failNextEditBox=true
local built,err=NS.ShowExportModal()
equal(built,false,'export construction failure contained')
equal(err,'api-error','construction reports fixed diagnostic reason')
equal(env.ForeverPulseExportFrame,nil,'failed construction never publishes global')
equal(nativeFontCreations,3,'failed export retry retains bounded native font roles')
equal(#env.UISpecialFrames,1,'failed construction never registers Escape frame')
main.fontSlider:SetValue(18)
NS.ShowExportModal()
local export=env.ForeverPulseExportFrame
equal(export~=nil,true,'retry publishes complete export frame')
equal(export.editBox.SetWordWrap,nil,'strict EditBox excludes unsupported SetWordWrap')
equal(export.editBox.fontHeight,18,'first export at18 owner scales once')
equal(export.editBox.internalFont.fontHeight,18,'first export at18 internal text scales once')
equal(export.editBox:GetText(),'ForeverPulse: no session selected.','empty history export constructs')
equal(#env.UISpecialFrames,2,'successful construction registers Escape once')
export:Hide();NS.ShowExportModal()
equal(env.ForeverPulseExportFrame,export,'reopen reuses complete cached export')
equal(#env.UISpecialFrames,2,'reopen never duplicates Escape registration')
local modeButtons={}
for _,button in ipairs(export.children) do
    if button.label then modeButtons[button.label:GetText()]=button end
end
modeButtons.Markdown.scripts.OnClick()
equal(export.editBox:GetText(),'No session selected.','empty history Markdown mode')
modeButtons.CSV.scripts.OnClick()
equal(export.editBox:GetText(),'target,zone,duration_seconds,spell,casts,declared_spell_cost,session_actual_mana_gained,session_actual_mana_spent,session_fsr_seconds,capture_mana,capture_fsr,unknown_cost_casts','empty history CSV mode')
modeButtons['Plain Text'].scripts.OnClick()
current={id='ui-fixture',duration=10,castCount=1128,spells={},events={}}
for i=1,47 do current.spells[tostring(i)]={label=string.format('Spell %02d',i),casts=48-i,actualSpent=i} end
env.ForeverPulseDB.sessions[1]=current
NS.RefreshUI()
local seen={}
repeat
    for _,row in ipairs(main.rows) do if row:IsShown() then seen[row.spell:GetText()]=true end end
    if not main.btnSpellNext.enabled then break end
    main.btnSpellNext.scripts.OnClick()
until false
local count=0;for _ in pairs(seen) do count=count+1 end
equal(count,47,'pager reaches all spells beyond twenty');equal(main.btnSpellNext.enabled,false,'last page next disabled')
main.fontSlider:SetValue(10);equal(main.spellRange:GetText():match('Spells 1%-')~=nil,true,'font change resets spell page')
NS.ShowExportModal()
export=env.ForeverPulseExportFrame
equal(export.resizable,true,'export explicitly resizable');equal(export:GetWidth(),440,'undersized export restored width bounded');equal(export:GetHeight(),660,'export restored height viewport bounded')
main.fontSlider:SetValue(12)
local brand
for _,child in ipairs(main.children) do
    for _,region in ipairs(child.regions) do
        if region.text and region.text:find('ForeverPulse',1,true) then brand=region end
    end
end
assert(brand,'expected main title region')
local narrowTitleWidth=brand:GetWidth()
main.fontSlider:SetValue(18);equal(export.editBox.fontHeight,18,'export body scales to font18')
equal(export.editBox.internalFont.fontHeight,18,'existing export internal text scales once at18')
equal(brand:GetWidth()>narrowTitleWidth,true,'title grows after font12 to18')
equal(brand:GetWidth()>=brand:GetUnboundedStringWidth(),true,'title reserves full unbounded width')
for _,button in ipairs(main.children) do
    if button.label then equal(button.label:GetWidth()>=button.label:GetUnboundedStringWidth(),true,'font18 button label fits '..button.label:GetText()) end
end
for _,text in ipairs(main.tableHeader.regions) do
    if text.kind=='FontString' then equal(text:GetWidth()>=text:GetUnboundedStringWidth(),true,'font18 heading fits '..text:GetText()) end
end
modeButtons.Markdown.scripts.OnClick();equal(export.editBox:GetText():find('| Spell |',1,true)~=nil,true,'populated Markdown export')
modeButtons.CSV.scripts.OnClick();equal(export.editBox:GetText():find('Spell 01',1,true)~=nil,true,'populated CSV export')
modeButtons['Plain Text'].scripts.OnClick();equal(export.editBox:GetText():find('ForeverPulse session',1,true)~=nil,true,'populated plain export')
main.fontSlider:SetValue(10);main.fontSlider:SetValue(18);equal(export.editBox.fontHeight,18,'font scale never compounds')
for _,grip in ipairs(main.children) do
    if grip.scripts.OnMouseDown and grip.scripts.OnMouseUp then
        grip.scripts.OnMouseDown(grip,'RightButton');equal(main.sizing==true,false,'resize ignores right button')
        grip.scripts.OnMouseDown(grip,'LeftButton');equal(main.sizing,true,'left button begins resize')
        main:Hide();equal(main.sizing,false,'hide ends resize')
    end
end
-- A new UI module instance models a reload with a saved font before its first export.
for _,savedFont in ipairs({18,10}) do
    env.ForeverPulseDB.fontSize=savedFont
    assert(loadfile(root..'/UI.lua','t',env))('ForeverPulse',NS)
    NS.InitUI();NS.ShowExportModal()
    local freshExport=env.ForeverPulseExportFrame
    equal(freshExport.editBox.fontHeight,12*savedFont/12,'fresh saved-font'..savedFont..' owner scales once')
    equal(freshExport.editBox.internalFont.fontHeight,12*savedFont/12,'fresh saved-font'..savedFont..' internal text scales once')
end
equal(nativeFontCreations,3,'UI module reloads reuse exactly three native role fonts')
if not _G.FOREVERPULSE_UI_SUITE then
 assert(loadfile((arg[2] or 'C:/Users/Sean Shaffer/Repo/ForeverPulse/tests/fixtures')..'/../ui-analysis.lua'))({NS=NS,env=env,main=main,equal=equal,analysis=analysis,settings=function() return settings end,export=export,history=function() return current end,shift=function(value) envShift=value end})
end
print(string.format('PASS %d assertions; Lua 5.3 semantic/frame mocks only, no live-client qualification.',checks))
