import lupa, sys, os
from lupa import LuaRuntime
L = LuaRuntime(unpack_returned_tuples=True)
mock = r'''
SECRET = {}
local secretMT = {}
function MakeSecret(v) local s = setmetatable({v=v}, secretMT); SECRET[s]=true; return s end
function issecretvalue(v) return SECRET[v] == true end
STATE = { energy=50, maxE=100, hp=1000, maxhp=1000, exists=true, player=true, canAttack=true, dead=false, secret=false, count=3, class="ROGUE" }
local function frameObj(name)
  local f = {alpha=1, shown=true, scripts={}, children={}}
  function f:SetSize() end function f:SetFrameStrata() end function f:SetClampedToScreen() end
  function f:SetMovable() end function f:EnableMouse(b) self.mouse=b end function f:RegisterForDrag() end
  function f:SetScript(k,fn) self.scripts[k]=fn end
  function f:Hide() if self.shown and self.scripts.OnHide then self.scripts.OnHide() end self.shown=false end
  function f:Show() if not self.shown and self.scripts.OnShow then self.scripts.OnShow() end self.shown=true end
  function f:SetFrameLevel(l) self.level=l end function f:GetFrameLevel() return self.level or 1 end
  function f:SetAllPoints() end function f:SetPoint(a,b,c,x,y) self.pt={a,c,x,y} end function f:ClearAllPoints() end
  function f:GetPoint() return "RIGHT", UIParent, "RIGHT", -1, 2 end
  function f:SetAlpha(a)
    if issecretvalue(a) then a = a.v end
    assert(type(a)=="number", "alpha must be number"); self.alpha=a end
  function f:SetScale(s) self.scale=s end
  function f:SetAttribute(k,v) assert(not COMBAT, "attr in combat"); self["attr_"..k]=v end function f:RegisterForClicks() end
  function f:RegisterEvent(e) end function f:RegisterUnitEvent(e) end
  function f:CreateTexture() local t={} t.CreateAnimationGroup=f.CreateAnimationGroup setmetatable(t,{__index=function() return function() end end}) return t end
  function f:CreateFontString() local t={text=""} function t:SetText(x) self.text=x end setmetatable(t,{__index=function() return function() end end}) return t end
  function f:CreateAnimationGroup() local g={} function g:CreateAnimation() local a={} setmetatable(a,{__index=function() return function() end end}) return a end setmetatable(g,{__index=function(t,k) if k=="CreateAnimation" then return rawget(g,k) end return function() end end}) return g end
  if name then _G[name]=f end
  return f
end
UIParent = frameObj()
FRAMES = {}
function CreateFrame(t, name, parent) local f=frameObj(name); f.shown = true; table.insert(FRAMES,f); return f end
function UnitClass() return "Rogue", STATE.class end
local function maybe(v) if STATE.secret then return MakeSecret(v) end return v end
function UnitPower() return maybe(STATE.energy) end
function UnitPowerMax() return STATE.maxE end
function UnitHealth() return maybe(STATE.hp) end
function UnitHealthMax() return STATE.maxhp end
function UnitExists() return STATE.exists end
function UnitIsDeadOrGhost() return STATE.dead end
function UnitCanAttack() return STATE.canAttack end
function UnitIsPlayer() return STATE.player end
function IsInInstance() return false, "none" end
COMBAT=false
function InCombatLockdown() return COMBAT end
DRIVERS={}
function RegisterStateDriver(f, k, v) assert(not COMBAT, "driver in combat"); DRIVERS[f]=v end
function UnregisterStateDriver(f, k) assert(not COMBAT, "driver in combat"); DRIVERS[f]=nil end
function GetBindingKey() return "F" end
function GetBindingText(k) return k end
C_Item = { GetItemCount=function() return STATE.count end, GetItemIconByID=function() return 1 end, GetItemNameByID=function() return "Thistle Tea" end }
C_Container = { GetItemCooldown=function() return 0,0 end }
Enum = { PowerType={Energy=3}, LuaCurveType={Linear=0, Step=1} }
C_CurveUtil = { CreateCurve=function()
  local c={pts={},type=0}
  function c:SetType(t) self.type=t end
  function c:AddPoint(x,y) table.insert(self.pts,{x,y}) end
  function c:Evaluate(x) local y=self.pts[1][2]; for _,p in ipairs(self.pts) do if x>=p[1] then y=p[2] end end return y end
  return c end }
function UnitPowerPercent(u,pt,unm,curve) local p=STATE.energy/STATE.maxE; return MakeSecret(curve and curve:Evaluate(p) or p) end
function UnitHealthPercent(u,pred,curve) local p=STATE.hp/STATE.maxhp; return MakeSecret(curve and curve:Evaluate(p) or p) end
SOUNDS=0
function PlaySound() SOUNDS=SOUNDS+1 end
SlashCmdList = {}
function print(...) end
'''
L.execute(mock)
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ChaProc.lua'), encoding='utf-8').read()
L.execute("ns={}")
fn = L.eval("function(src) local f, err = load(src, 'ChaProc.lua'); if not f then error(err) end; return f end")(src)
fn("ChaProc", L.eval("ns"))
G = L.globals()
driver = None
for f in G.FRAMES.values():
    if f.scripts and f.scripts.OnEvent: driver = f
driver.scripts.OnEvent(driver, "PLAYER_LOGIN")
ns = L.eval("ns")
proc = G.ChaProcFrame
L.execute("for i,f in ipairs(FRAMES) do if rawequal(f, ChaProcFrame) then EG=FRAMES[i+1]; HG=FRAMES[i+2] end end")
eg, hg = G.EG, G.HG

def check(label, expect, **st):
    for k, v in st.items(): G.STATE[k] = v
    ns.Evaluate()
    on = bool(proc.shown) and eg.alpha * hg.alpha > 0.5
    print(f"{'OK  ' if on == expect else 'FAIL'} {label}: visible={on} (expected {expect})")
    return on == expect

def t(label, cond):
    print(("OK  " if cond else "FAIL") + " " + label)
    r.append(bool(cond))

r = []
base = dict(exists=True, dead=False, canAttack=True, count=3, player=True, hp=1000)
mob = lambda hp: {**base, 'player': False, 'hp': hp}

G.STATE.secret = False
for e, exp in [(50,False),(20,False),(4,True),(10,True),(20,True),(27,True),(28,False),(15,False),(3,True),(30,False)]:
    r.append(check(f"[readable] player, energy {e}", exp, energy=e, **base))
r.append(check("[readable] no target, energy 2", False, energy=2, **{**base, 'exists': False}))
r.append(check("[readable] target acquired at energy 15", True, energy=15, **base))
r.append(check("[readable] energy 40", False, energy=40, **base))
r.append(check("[readable] mob, energy 3, health 20%", True, energy=3, **mob(200)))
r.append(check("[readable] mob, energy 20, health 20% (latched)", True, energy=20, **mob(200)))
r.append(check("[readable] mob, energy 20, health 60%", False, energy=20, **mob(600)))
r.append(check("[readable] mob, energy 30, health 20%", False, energy=30, **mob(200)))
r.append(check("[readable] friendly target", False, energy=2, **{**base, 'canAttack': False}))
r.append(check("[readable] no tea in bags", False, energy=2, **{**base, 'count': 0}))

G.STATE.secret = True
for e, exp in [(50,False),(27,True),(4,True),(28,False)]:
    r.append(check(f"[secret, wide] player, energy {e}", exp, energy=e, **base))
r.append(check("[secret, wide] mob, energy 10, health 20%", True, energy=10, **mob(200)))
r.append(check("[secret, wide] mob, energy 10, health 30%", False, energy=10, **mob(300)))
G.SlashCmdList.CHAPROC("wide off")
for e, exp in [(27,False),(4,True),(5,False)]:
    r.append(check(f"[secret, strict] player, energy {e}", exp, energy=e, **base))
G.SlashCmdList.CHAPROC("wide on")

G.STATE.secret = False
G.SlashCmdList.CHAPROC("hideat 40")
r.append(check("hideat 40: energy 3", True, energy=3, **base))
r.append(check("hideat 40: energy 35 stays", True, energy=35, **base))
r.append(check("hideat 40: energy 40 hides", False, energy=40, **base))
G.SlashCmdList.CHAPROC("hp 50")
r.append(check("hp 50: mob, energy 4, health 40%", True, energy=4, **mob(400)))
G.SlashCmdList.CHAPROC("mob off")
r.append(check("mob off", False, energy=4, **mob(100)))
G.SlashCmdList.CHAPROC("reset")
r.append(check("reset: energy 4", True, energy=4, **base))
r.append(check("reset: energy 28 hides", False, energy=28, **base))
G.SlashCmdList.CHAPROC("test")
r.append(check("test mode", True, exists=False))
G.SlashCmdList.CHAPROC("test")
G.SlashCmdList.CHAPROC("status")

cb = G.ChaProcClickButton
def drv(): return L.eval("DRIVERS[ChaProcClickButton]")
t("click: state driver registered", drv() == "[combat,harm,nodead] show; hide")
t("click: item 7676", cb.attr_item == "item:7676" and cb.attr_type == "item")
t("click: above the proc", cb.level > G.ChaProcFrame.GetFrameLevel(G.ChaProcFrame))
G.SlashCmdList.CHAPROC("move")
t("click: move mode disables the area", drv() is None and not cb.shown)
G.SlashCmdList.CHAPROC("move")
t("click: locking re-enables it", drv() is not None)
G.SlashCmdList.CHAPROC("click off")
t("click: off", drv() is None and not cb.shown)
G.COMBAT = True
G.SlashCmdList.CHAPROC("click on")
G.SlashCmdList.CHAPROC("item 1234")
t("click: nothing changes in combat", drv() is None and cb.attr_item == "item:7676")
G.COMBAT = False
driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED")
t("click: applied after combat", drv() is not None and cb.attr_item == "item:1234" and G.ChaProcUseButton.attr_item == "item:1234")
G.SlashCmdList.CHAPROC("scale 1.5")
t("click: follows scale", cb.scale == 1.5)

print("sounds played:", G.SOUNDS)
print("ALL PASS" if all(r) else "SOME FAILED")
sys.exit(0 if all(r) else 1)
