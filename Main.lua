local ADDON = "PodricsAuctionPriceAssistant"
local db, listener
local status = "Waiting for Auctionator"
local lastReply, senders = -math.huge, {}
local function now() return time() end
local function say(msg) print("PAPA: " .. msg) end
local function market()
  local a = Auctionator
  local k = a and a.State and a.State.CurrentRealm
  if type(k) == "string" and k ~= "" then return k end
end
local function snapshot()
  local k = market()
  return k and db and db.markets[k]
end
local function validPrice(v)
  return type(v) == "number" and v > 0 and v < math.huge
end
local function itemID(link)
  return tonumber(type(link) == "string" and link:match("|Hitem:(%d+)"))
end
local function money(v)
  v = math.floor(v + .5)
  local g, s, c = math.floor(v/10000), math.floor(v/100)%100, v%100
  if g > 0 then return string.format("%dg %02ds %02dc",g,s,c) end
  if s > 0 then return string.format("%ds %02dc",s,c) end
  return c .. "c"
end
local function age(t)
  local m = math.max(0,math.floor((now()-t)/60))
  if m == 0 then return "just now" end
  if m < 60 then return m .. "m ago" end
  if m < 1440 then return math.floor(m/60) .. "h " .. m%60 .. "m ago" end
  return math.floor(m/1440) .. "d ago"
end
local function callAPI(method, id)
  local a = Auctionator and Auctionator.API and Auctionator.API.v1
  if not a or type(a[method]) ~= "function" then return nil end
  local ok, v = pcall(a[method], ADDON, id)
  if ok then return v end
end
local function gear(id)
  local a = Auctionator and Auctionator.Utilities
  if C_Item and C_Item.GetItemInfoInstant and a and a.IsEquipment then
    local ok, result = pcall(function()
      local class = select(6,C_Item.GetItemInfoInstant(id))
      return class == nil or a.IsEquipment(class)
    end)
    if ok then return result end
  end
  return true -- conservative label if the item type cannot be determined
end
local function quote(link)
  local id = itemID(link)
  if not id or id < 1 then return nil end
  if not market() then return ": Auctionator price database not ready." end
  local s = snapshot()
  local label = gear(id) and " (base item; variants may differ)" or ""
  if s and s.at and s.items then
    local suffix = "; AH scan " .. age(s.at)
    if s.failed and s.failed >= s.at then suffix = suffix .. "; latest scan failed" end
    local p = s.items[id]
    if validPrice(p) then return ": " .. money(p) .. " each" .. label .. suffix .. "." end
    return ": no buyout recorded in last full scan (" .. age(s.at) .. ")."
  end
  local p = callAPI("GetAuctionPriceByItemID",id)
  if not validPrice(p) then return ": no Auctionator price available." end
  local days = callAPI("GetAuctionAgeByItemID",id)
  local seen = type(days) == "number" and days >= 0 and (days == 0 and "seen today" or (days .. "d old")) or "age unknown"
  return ": " .. money(p) .. " each" .. label .. "; cached AH quote, " .. seen .. "."
end
-- Accept exactly one normal WoW item hyperlink after the command, no free text.
local function parse(msg)
  if type(msg) ~= "string" then return nil end
  local cmd, rest = msg:match("^%s*(%S+)%s+(.+)$")
  if not cmd or cmd:lower() ~= "?price" then return nil end
  local link = rest:match("^(|c%x%x%x%x%x%x%x%x|Hitem:[%d:%-]+|h%[[^%]|\r\n]+%]|h|r)%s*$")
    or rest:match("^(|cn[%w_]+:|Hitem:[%d:%-]+|h%[[^%]|\r\n]+%]|h|r)%s*$")
    or rest:match("^(|Hitem:[%d:%-]+|h%[[^%]|\r\n]+%]|h)%s*$")
  return link and itemID(link) and link or nil
end
local function response(link)
  local q = quote(link)
  if not q then return nil end
  -- Keep links intact; long links use a numeric identifier instead of truncating markup.
  local text = link .. q
  if #text > 250 then text = "Item #" .. itemID(link) .. q end
  return text
end
local function ownMessage(sender,guid)
  local own = UnitGUID and UnitGUID("player")
  if guid and guid ~= "" and own then return guid == own end
  local name, realm
  if UnitFullName then name,realm = UnitFullName("player") end
  name = name or (UnitName and UnitName("player"))
  if not name then return false end
  local normal = name .. (realm and realm ~= "" and "-" .. realm or "")
  return sender == name or sender == normal
end
local function onChat(event,msg,sender,guid)
  if not db or not db.enabled or type(sender) ~= "string" or sender == "" or ownMessage(sender,guid) then return end
  local source = event == "CHAT_MSG_GUILD" and "guild" or "whisper"
  if not db[source] then return end
  -- Forever can block addon-generated guild chat; respond privately to the requester.
  local channel = "WHISPER"
  local link = parse(msg)
  if not link then return end
  local t = GetTime()
  if t-lastReply < 2 or (senders[sender] and t-senders[sender] < 5) then return end
  local text = response(link)
  if not text then return end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not send then return end
  lastReply, senders[sender] = t,t
  for name, stamp in pairs(senders) do if t-stamp > 60 then senders[name] = nil end end
  local ok, err = pcall(send,text,channel,nil,sender)
  if not ok then status = "Chat reply failed: " .. tostring(err) end
end
local function capture(kind,rows)
  local items = {}
  for _,row in pairs(rows) do
    if type(row) == "table" then
      local id,p
      if kind == "IncrementalScan" then
        id = type(row.itemKey) == "table" and tonumber(row.itemKey.itemID)
        if (tonumber(row.totalQuantity) or 0) > 0 then p = tonumber(row.minPrice) end
      else
        local info = row.replicateInfo or row.auctionInfo
        if type(info) == "table" then
          id = itemID(row.itemLink) or tonumber(info[17])
          local count,buyout = tonumber(info[3]),tonumber(info[10])
          if count and count > 0 and validPrice(buyout) then p = buyout/count end
        end
      end
      if id and id > 0 and validPrice(p) then
        p = math.ceil(p)
        if not items[id] or p < items[id] then items[id] = p end
      end
    end
  end
  return items
end
local function register()
  if listener then return end
  local a = Auctionator
  if not a or not a.EventBus then return end
  local events, map, active = {},{},{}
  for _,kind in ipairs({"FullScan","IncrementalScan"}) do
    local ev = a[kind] and a[kind].Events
    if ev and ev.ScanStart and ev.ScanComplete and ev.ScanFailed then
      for _,phase in ipairs({"ScanStart","ScanComplete","ScanFailed"}) do
        events[#events+1] = ev[phase]
        map[ev[phase]] = {kind,phase}
      end
    end
  end
  if #events == 0 then status = "Scan events unavailable; cached quotes only"; return end
  local obj = {ReceiveEvent=function(_,event,rows)
    local meta = map[event]
    if not meta or not db then return end
    local kind,phase = meta[1],meta[2]
    if phase == "ScanStart" then active[kind] = market(); return end
    local k = active[kind]; active[kind] = nil
    if not k or k ~= market() then return end
    if phase == "ScanComplete" and type(rows) == "table" then
      local ok, items = pcall(capture,kind,rows)
      if ok then
        db.markets[k] = {at=now(),items=items}
        status = "Full scan captured"
      else
        status = "Scan capture failed; previous data retained"
        if db.markets[k] then db.markets[k].failed=now() end
      end
    else
      local previous = db.markets[k]
      if previous then previous.failed = now() end
      status = "Scan failed or payload unavailable; previous data retained"
    end
  end}
  local ok = pcall(a.EventBus.Register,a.EventBus,obj,events)
  if ok then listener=obj; status="Listening for Auctionator full scans" else status="Scan listener unavailable; cached quotes only" end
end
local function init()
  if db then register(); return end
  PodricsAuctionPriceAssistantDB = type(PodricsAuctionPriceAssistantDB)=="table" and PodricsAuctionPriceAssistantDB or {}
  db=PodricsAuctionPriceAssistantDB
  db.markets=type(db.markets)=="table" and db.markets or {}
  for _,k in ipairs({"enabled","guild","whisper"}) do if type(db[k])~="boolean" then db[k]=true end end
  register()
end
SLASH_PODRICPRICE1="/papa"
SlashCmdList.PODRICPRICE=function(msg)
  if not db then init() end
  msg = msg or ""
  local key, val = msg:lower():match("^%s*(%w+)%s+(%w+)%s*$")
  if (key=="guild" or key=="whisper") and (val=="on" or val=="off") then db[key]=val=="on"; say(key.." "..val); return end
  local cmd=msg:match("^%s*(%w+)%s*$")
  if cmd=="on" or cmd=="off" then db.enabled=cmd=="on"; say(cmd); return end
  local link = parse("?price " .. (msg:match("^%s*test%s+(.+)$") or ""))
  if link then say(response(link) or "No quote"); return end
  local s=snapshot()
  say(status .. "; " .. (s and s.at and ("full scan "..age(s.at)) or "no captured full scan; cached quotes only"))
  say("Replies: "..(db.enabled and "on" or "off").." | guild requests: "..tostring(db.guild).." | whisper requests: "..tostring(db.whisper).." (all replies by whisper)")
  say("/papa on|off; /papa guild on|off; /papa whisper on|off; /papa test [linked item]")
end
local frame=CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("CHAT_MSG_GUILD")
frame:RegisterEvent("CHAT_MSG_WHISPER")
frame:SetScript("OnEvent",function(_,event,...)
  if event=="ADDON_LOADED" then if (...)==ADDON then init() end
  elseif event=="PLAYER_LOGIN" then init()
  else local msg,sender=...; onChat(event,msg,sender,select(12,...)) end
end)
