local context = ...
if type(context) ~= 'table' then
    _G.FOREVERPULSE_UI_ONLY = true
    assert(loadfile((arg[2] or 'C:/Users/Sean Shaffer/Repo/ForeverPulse/tests/fixtures') .. '/../regression.lua'))()
    return
end
local NS, main, equal, analysis = context.NS, context.main, context.equal, context.analysis
-- The strict EditBox mock rejects unknown native methods and models one-way owner font propagation.
main = context.env.ForeverPulseMainFrame
main.tabs.analysis.scripts.OnClick()
equal(main.analysis:IsShown(),true,'analysis is the live default view')
equal(main.historyControls[1]:IsShown(),false,'analysis hides historical session navigation')
equal(main.analysis.pace:GetText():find('Time unavailable',1,true)~=nil,true,'learning never invents forecast numbers')
analysis.state='ready';analysis.asOf=21
analysis.pace={state='ready',sampleCount=8,windowSeconds=20,secondsLow=30,secondsHigh=45}
analysis.recovery={state='learning',sampleCount=2,windowSeconds=4,reason='insufficient-data'}
analysis.alerts={{id='reserve',text='Reserve reached'}}
NS.RefreshUI()
equal(main.analysis.pace:GetText():find('30-45 sec',1,true)~=nil,true,'ready empirical range displayed')
equal(main.alertStrip:GetText(),'Reserve reached','local visual alert displayed')
analysis.state='paused';NS.RefreshUI()
equal(main.alertStrip:GetText(),'','paused outlook clears stale visual alerts')
main.tabs.alerts.scripts.OnClick()
local fields=main.alerts.fields
fields.reservePercent:SetText('70');fields.readinessPercent:SetText('75');fields.runwaySeconds:SetText('15')
main.alerts.apply.scripts.OnClick()
equal(context.settings().reservePercent,20,'invalid ordering leaves saved settings intact')
equal(main.alerts.message:GetText():find('Next-fight target is too low',1,true)~=nil,true,'invalid ordering gives visible reason')
fields.reservePercent:SetText('not a number');main.alerts.apply.scripts.OnClick()
equal(context.settings().reservePercent,20,'invalid numeric input leaves saved settings intact')
fields.reservePercent:SetText('25');fields.readinessPercent:SetText('85');main.alerts.apply.scripts.OnClick()
equal(context.settings().reservePercent,25,'valid complete thresholds commit')
equal(context.settings().readinessPercent,85,'readiness threshold commits together')
NS.ShowExportModal()
local modal=context.env.ForeverPulseExportFrame
modal.jsonButton.scripts.OnClick()
equal(modal.editBox:GetText():find('ForeverPulseCombatLog',1,true)~=nil,true,'JSON export mode uses canonical local exporter')
main.tabs.analysis.scripts.OnClick()
local old=NS.GetAnalysisSnapshot
NS.GetAnalysisSnapshot=function() error('private API failure') end
local ok,reason=NS.RefreshUI()
equal(ok,false,'UI render exception contained')
equal(reason,'api-error','render exception returns fixed reason')
equal(main.alertStrip:GetText(),'','render failure clears alerts')
equal(main.statusText:GetText(),'UI unavailable; see diagnostics','render failure is visible')
NS.GetAnalysisSnapshot=old;NS.RefreshUI()
equal(main.statusText:GetText(),'READY','UI recovers on next successful refresh')

main.tabs.spells.scripts.OnClick()
local historyGetter=NS.GetSessionSnapshot
NS.GetSessionSnapshot=function(index)
 local session=historyGetter(index)
 if not session then return nil end
 local copy={};for key,value in pairs(session) do copy[key]=value end
 return copy
end
main.btnSpellNext.scripts.OnClick()
local page=main.spellRange:GetText()
NS.RefreshUI()
equal(main.spellRange:GetText(),page,'fresh sanitized snapshot preserves page by session id')
local session=historyGetter(1)
for _,spell in pairs(session.spells) do spell.costKnown=false end
NS.RefreshUI()
equal(main.rows[1].cost:GetText(),'Unavailable','unknown spell cost is unavailable rather than zero')
NS.GetSessionSnapshot=historyGetter

-- Resource failure must not erase independent active-session cadence.
main.tabs.analysis.scripts.OnClick()
local oldStatus=NS.GetTrackerStatus
NS.GetTrackerStatus=function() return 'CASTS ONLY',{1,1,1} end
analysis.state='paused';analysis.reason='restricted'
analysis.cadence={scope='session',sessionId='fp-10-1',state='ready',castCount=3,duration=10,
 castsPerMinute=18,intervalCount=2,medianInterval=2.5,longestInterval=3,partial=false}
analysis.alerts={{id='reserve',text='stale reserve alert'}}
NS.RefreshUI()
equal(main.statusText:GetText(),'CASTS ONLY','top status preserves readable cast tracking')
equal(main.analysis.heading:GetText():find('This fight: 3 casts | 18.0/min',1,true)~=nil,true,'live cadence uses full active-session duration')
equal(main.analysis.intervals:GetText():find('2 intervals | median 2.5s | longest 3.0s',1,true)~=nil,true,'live sampled intervals remain visible with secret mana')
equal(main.analysis.pace:GetText():find('Time unavailable',1,true)~=nil,true,'secret mana keeps resource forecast paused')
equal(main.alertStrip:GetText(),'','casts-only view never revives resource alerts')
analysis.cadence={scope='session',state='learning',reason='no-active-session',castCount=0,duration=0,intervalCount=0,partial=false}
NS.RefreshUI()
equal(main.analysis.heading:GetText(),'No active fight','completed history is never displayed as live cadence')
equal(main.analysis.intervals:GetText():find('2.5',1,true)==nil,true,'no active session clears previous interval measurements')
NS.GetTrackerStatus=oldStatus

-- Historical resources retain capability meaning; declared cost is not actual spending.
local history=context.history()
history.duration=10;history.castCount=3
history.events={{sequence=1,t=1,kind='cast',spellId=1,cost=100},
 {sequence=2,t=3,kind='cast',spellId=1,cost=100},{sequence=3,t=6,kind='cast',spellId=1,cost=100}}
history.capture={casts='complete',costs='complete',mana='unavailable',fsr='unavailable'}
history.quality={partial=true,omittedEvents=0,gaps=1}
history.manaGained=nil;history.manaSpent=nil;history.fsrSeconds=nil
history.knownSpellCostTotal=300;history.unknownCostCasts=0
for _,spell in pairs(history.spells) do spell.actualSpent=0;spell.baseCost=100;spell.costKnown=true end
main.tabs.spells.scripts.OnClick();NS.RefreshUI()
equal(main.metaText:GetText():find('Selected fight',1,true)~=nil,true,'history cadence is explicitly selected-session scope')
equal(main.metaText:GetText():find('18.0/min',1,true)~=nil,true,'history aggregate cast rate survives unavailable resources')
equal(main.resourceSummary:GetText():find('Mana Unavailable',1,true)~=nil,true,'unknown mana never becomes zero gain or spent')
equal(main.resourceSummary:GetText():find('FSR Unavailable',1,true)~=nil,true,'unknown FSR never becomes zero')
equal(main.resourceSummary:GetText():find('Known cost total 300',1,true)~=nil,true,'known subtotal remains separately labelled')
equal(main.rows[1].cost:GetText(),'Unavailable','known API base cost never becomes recorded subtotal fallback')
for _,spell in pairs(history.spells) do spell.declaredCostTotal=45;spell.actualSpent=99999 end
NS.RefreshUI()
equal(main.rows[1].cost:GetText(),'45','known cost column consumes only sanitized declaredCostTotal')
for _,spell in pairs(history.spells) do spell.costKnown=false end
NS.RefreshUI()
equal(main.rows[1].cost:GetText(),'>=45','partial declared cost row is visibly a lower bound')
history.capture.mana='partial';history.capture.fsr='partial'
history.manaGained=20;history.manaSpent=5;history.fsrSeconds=2
NS.RefreshUI()
equal(main.resourceSummary:GetText():find('Mana +20.0 / -5.0 (observed only)',1,true)~=nil,true,'partial resource amount explicitly labelled observed')
equal(main.resourceSummary:GetText():find('-5.0 (observed only)',1,true)~=nil,true,'partial spent is observed subtotal not full net')
equal(main.resourceSummary:GetText():find('FSR Observed only: 2.0s',1,true)~=nil,true,'partial FSR retains observed seconds')
history.capture={casts='legacy',costs='legacy',mana='legacy',fsr='legacy'}
NS.RefreshUI()
equal(main.resourceSummary:GetText():find('Older record: resource coverage was not recorded.',1,true)~=nil,true,'legacy resources do not acquire complete coverage')
equal(main.resourceSummary:GetText():find('>=300',1,true)~=nil,true,'legacy declared cost is qualified lower-bound evidence')
history.capture={casts='complete',costs='complete',mana='complete',fsr='complete'}
history.manaGained=0;history.manaSpent=0;history.fsrSeconds=0
NS.RefreshUI()
equal(main.resourceSummary:GetText():find('Mana +0.0 / -0.0',1,true)~=nil,true,'complete observed zero amounts remain real values')
equal(main.resourceSummary:GetText():find('FSR 0.0s',1,true)~=nil,true,'complete observed zero FSR remains a real value')

-- Keyboard behavior consumes the actual composed form and the same Save callback.
main.tabs.alerts.scripts.OnClick()
equal(main.offlineReview:IsShown(),false,'Alerts hides overlapping Offline Review control')
equal(main.alerts.apply:IsShown(),true,'Alerts retains dedicated Save alerts action')
local inputs=main.alerts.inputs
inputs[1]:SetFocus()
equal(main.alerts.fieldLabels[1]:GetText():sub(1,2),'> ','focused field has a textual marker')
inputs[1].scripts.OnTabPressed()
equal(inputs[2].focused,true,'Tab moves to next field')
inputs[2].scripts.OnTabPressed()
equal(inputs[3].focused,true,'Tab reaches third field')
inputs[3].scripts.OnTabPressed()
equal(inputs[1].focused,true,'Tab wraps to first field')
context.shift(true);inputs[1].scripts.OnTabPressed();context.shift(false)
equal(inputs[3].focused,true,'Shift Tab wraps to previous field')
fields.reservePercent:SetText('30');fields.readinessPercent:SetText('90')
equal(main.alerts.message:GetText(),'Unsaved changes','editable drafts have explicit unsaved state')
inputs[3].scripts.OnEnterPressed()
equal(context.settings().reservePercent,30,'Enter commits same validated alert settings')
equal(main.alerts.message:GetText(),'Saved','successful save has explicit saved state')
fields.reservePercent:SetText('75');fields.readinessPercent:SetText('80');inputs[1].scripts.OnEnterPressed()
equal(context.settings().reservePercent,30,'invalid Enter does not mutate saved settings')
equal(inputs[2].focused,true,'invalid ordering focuses the offending target field')
equal(main.alerts.message:GetText():find('Not saved:',1,true)~=nil,true,'invalid keyboard save is visibly an error')
fields.reservePercent:SetText('35');fields.readinessPercent:SetText('95')
inputs[2].scripts.OnEscapePressed()
equal(fields.readinessPercent:GetText(),'90','Escape restores only the field last saved value')
equal(fields.reservePercent:GetText(),'35','Escape preserves another unsaved field')
equal(inputs[2].focused,false,'Escape clears field focus')
equal(main.alerts.message:GetText(),'Unsaved changes','other drafts remain explicitly unsaved')
inputs[1]:SetFocus();main.tabs.analysis.scripts.OnClick()
equal(inputs[1].focused,false,'switching panels releases threshold focus')
equal(fields.reservePercent:GetText(),'35','switching panels preserves draft without save')
main.tabs.alerts.scripts.OnClick();inputs[1]:SetFocus();main:Hide()
equal(inputs[1].focused,false,'hiding window releases threshold focus')
equal(context.settings().reservePercent,30,'hiding window never implicitly saves drafts')
main.help.scripts.OnClick()
local help=context.env.ForeverPulseExportFrame.editBox:GetText()
equal(help:find('Spell cost comes from the spell API. It is not measured mana spent.',1,true)~=nil,true,'Help exposes cost provenance without hover')
equal(help:find('wand uptime remain unavailable',1,true)~=nil,true,'Help preserves removed GUI metric limitations')
equal(main.tabs.alerts.label:GetText(),'[Alerts]','selected Alerts remains explicit after hide and Help')
equal(main.tabs.analysis.label:GetText(),'Overview','unselected Overview does not claim selection')
main.tabs.analysis.scripts.OnClick()
equal(main.tabs.analysis.label:GetText(),'[Overview]','selected Overview tab has textual treatment')
equal(main.tabs.alerts.label:GetText(),'Alerts','previous Alerts tab releases textual selection')

-- Native templates own their label and all three scaled font states.
main.fontSlider:SetValue(18)
local nativeTab=main.tabs.analysis
local fontStringCount=0
for _,region in ipairs({nativeTab:GetRegions()}) do if region:GetObjectType()=='FontString' then fontStringCount=fontStringCount+1 end end
equal(nativeTab.template,'UIPanelButtonTemplate','actions use stock panel button template')
equal(nativeTab:GetText(),'[Overview]','native button owner and selected label stay consistent')
equal(main.btnAuto:GetText(),main.btnAuto.label:GetText(),'native Auto owner and label stay consistent')
equal(fontStringCount,1,'native button has exactly one template-owned text label')
equal(nativeTab.label,nativeTab:GetFontString(),'UI scales the existing native label owner')
equal(nativeTab.label.fontWrites or 0,0,'template label never receives recursive SetFont')
equal(nativeTab.label.fontHeight,18,'normal native font scales once')
nativeTab.scripts.OnEnter(nativeTab)
equal(nativeTab.label.fontHeight,18,'hover state retains selected font size')
nativeTab.scripts.OnLeave(nativeTab)
equal(nativeTab.label.fontHeight,18,'leave restores same scaled normal role')
nativeTab:SetEnabled(false)
equal(nativeTab.label.fontHeight,18,'disabled state retains selected font size')
nativeTab:SetEnabled(true)
main.fontSlider:SetValue(12);main.fontSlider:SetValue(18)
equal(nativeTab.label.fontHeight,18,'native role font changes never compound')
equal(nativeTab.normalFont.copiedFrom.fontHeight,12,'shared game font source stays unchanged')
equal(main.backdrop.bgFile,'Interface\\DialogFrame\\UI-DialogBox-Background','main window uses native dialog background')
equal(main.backdrop.edgeSize,32,'native dialog edge geometry preserved')
equal(main.backdrop.insets.left,11,'native dialog canonical left inset preserved')
equal(main.backdrop.insets.right,12,'native dialog canonical right inset preserved')
equal(main.fontSlider.template,'UISliderTemplate','font control uses stock native slider skin')
