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
equal(main.analysis.pace:GetText():find('Learning',1,true)~=nil,true,'learning never invents forecast numbers')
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
equal(main.alerts.message:GetText():find('reserve + 10',1,true)~=nil,true,'invalid ordering gives visible reason')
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
equal(main.rows[1].cost:GetText(),'N/A','unknown spell cost is unavailable rather than zero')
NS.GetSessionSnapshot=historyGetter
