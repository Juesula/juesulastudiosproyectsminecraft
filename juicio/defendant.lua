-- AI COURT 3.0 beta.1 | defendant
-- Terminal del acusado: introduce sala, ID de juicio, estrado y codigo del juez.
-- Copia solo este archivo al ordenador correspondiente. Ejecuta defendant desde la shell.
-- Requiere CC:Tweaked; DirectGPU es opcional, excepto para el modo visual por pixeles.
-- No requiere copiar ningun otro archivo Lua. Los modulos se instalan automaticamente.
local bundled = {
  court_client = [=[
local C=require("court_common")
local N=require("court_net")
local U=require("court_ui")
local M={}
local requestTypes={
 {id="word",label="Pedir la palabra"},{id="opinion",label="Exponer opinion"},{id="disagree",label="Discrepar / objetar"},
 {id="clarify",label="Pedir aclaracion"},{id="question",label="Proponer pregunta"},{id="evidence",label="Aportar declaracion o prueba"},
 {id="source",label="Solicitar una fuente"},{id="correct",label="Rectificar declaracion"},{id="error",label="Senalar error de la IA"},
 {id="recess",label="Pedir receso"},{id="mediation",label="Proponer mediacion"},{id="recusal",label="Solicitar revision de imparcialidad"},{id="lawyer",label="Pedir intervencion de abogado"}}
function M.run(role)
 local c,path=C.config(role);local r=N.client(c,role);local ui=U.new(role,c)
 local function rpc(op,a)local v,e=r.call(op,a);if not v then error(e,0)end;return v end
 local function page(op,title,fmt)
  local offset=0
  while true do
   local p=rpc(op,{offset=offset});local str={}
   for _,v in ipairs(p.items or {})do str[#str+1]=fmt(v)end
   ui.view(title,table.concat(str,"\n\n"))
   if offset+#(p.items or {})>=p.total then return end
   if ui.choose(title,"Hay mas resultados",{{id="next",label="Pagina siguiente"}})~="next" then return end
   offset=offset+#p.items
  end
 end
 local joined=false
 while true do
  local ok,err=pcall(function()
   if not joined then rpc("join");joined=true end
   local s=rpc("state")
   local opts={};local function add(id,label,detail)opts[#opts+1]={id=id,label=label,detail=detail}end
   if s.pending then add("answer","Responder al juez","Pregunta pendiente #"..s.pending.id);add("silence","Guardar silencio","Sin inferir culpabilidad")end
   if s.phase~="final" and s.phase~="suspended" then
    if s.phase~="registration" then add("request","Intervenir en el juicio","Solicitudes, opiniones, objeciones")end
    if s.self.helper then add("team","Mensaje privado de equipo")end
    if s.self.lawyer=="private" then add("consult","Consultar a abogado IA","Privado")end
   elseif s.phase=="final" and s.verdict then add("verdict","Ver resultado y fundamentos");add("appeal","Impugnar sentencia");if #(s.appeals or {})>0 then add("appeals","Revisiones de impugnacion")end end
   add("act","Consultar el acta");add("rules","Normas del juicio");add("sources","Fuentes consultadas");add("team_view","Buzon privado");add("public","Ultima intervencion");add("config","Cambiar juicio / terminal")
   local selected,why=ui.choose(s.self.name.."  /  ESTRADO "..c.slot,C.label(s.phase).." | #"..C.id(s.id).." | "..#(s.requests or {}).." solicitudes",opts,4)
   if not selected then if why=="back" then local x=ui.choose("Cerrar terminal","La sesion queda registrada.",{{id="exit",label="Salir"},{id="stay",label="Volver"}});if x=="exit" then error("EXIT_COURT",0)end end;return end
   if selected=="answer" then
    local text=ui.prompt("Pregunta del juez",s.pending.text)
    if text~="" then rpc("answer",{questionId=s.pending.id,text=text})end
   elseif selected=="silence" then if ui.choose("Guardar silencio","Confirmar que no responderas esta pregunta?",{{id="yes",label="Confirmar"},{id="no",label="Cancelar"}})=="yes" then rpc("answer",{questionId=s.pending.id,silence=true})end
   elseif selected=="request" then local kind=ui.choose("Intervenir","El juez debe resolver cada solicitud.",requestTypes);if kind then local text=ui.prompt("Tu solicitud",kind);if text~="" then rpc("request",{kind=kind,text=text})end end
   elseif selected=="team" or selected=="consult" then
    local text=ui.prompt(selected=="team" and "Mensaje privado" or "Consulta privada","Solo tu equipo y el operador autorizado.")
    if text~="" then rpc(selected,{text=text})end
   elseif selected=="team_view" then page("team_messages","Buzon de equipo",function(v)return v.role:upper()..": "..v.text end)
   elseif selected=="act" then page("events","Acta publica",function(v)return "#"..v.id.." "..v.role:upper().." "..(v.slot>0 and v.slot or "").."\n"..v.text end)
   elseif selected=="rules" then page("rules","Normas congeladas",function(v)return "NORMA "..v.id.."\n"..v.text end)
   elseif selected=="sources" then page("sources","Referencias externas",function(v)return v.title.."\n"..v.excerpt.."\n"..v.url end)
   elseif selected=="public" then ui.public(s,1);ui.view("Ultima intervencion",s.speech and s.speech.text or "")
   elseif selected=="verdict" then ui.verdict(s,c.slot);ui.view(s.verdict.outcome:upper(),s.verdict.reason)
   elseif selected=="appeals" then local lines={};for _,v in ipairs(s.appeals or {})do lines[#lines+1]="#"..v.id.." "..v.status.."\n"..v.text.."\n"..(v.review or "Pendiente")end;ui.view("Revisiones",table.concat(lines,"\n\n"))
   elseif selected=="appeal" then local text=ui.prompt("Impugnacion","Describe el error concreto de la sentencia.");if text~="" then rpc("appeal",{text=text})end
   elseif selected=="config" then
    if ui.choose("Cambiar configuracion","Se elimina solo la configuracion local, no el expediente.",{{id="yes",label="Confirmar y salir"},{id="no",label="Cancelar"}})=="yes" then
     for _,p in ipairs({path,path..".bak",path..".tmp"})do if fs.exists(p) then fs.delete(p)end end
     error("EXIT_COURT",0)
    end
   end
  end)
  if not ok then
   if tostring(err):find("EXIT_COURT",1,true)then return end
   joined=false;ui.notice("Conexion u operacion detenida",err)
  end
 end
end
function M.screen(role)
 local c=C.config(role);local r=N.client(c,role);local ui=U.new(role,c)
 local last,animated,opened,page=nil,nil,nil,1;local lastPage=0
 local mon=not ui.gpu and peripheral.find("monitor") or nil
 local function fallback(s)
  if not mon then return end
  pcall(function()
   mon.setTextScale(1);local w,h=mon.getSize();local v=s.verdict
   local bg=colors.gray;local header="ESPERANDO JUICIO";local body=""
   if role=="verdict" then
    local p=s.participants and s.participants[c.slot];if p then bg=colors.black;header=p.name.." - EN PROCESO" end
    if v then bg=v.outcome=="absolved" and colors.green or v.outcome=="convicted" and colors.red or colors.orange;header=v.outcome:upper();body=v.reason end
   elseif s.speech then bg=colors.black;header=s.speech.role:upper();body=s.speech.text end
   mon.setBackgroundColor(bg);mon.setTextColor(colors.white);mon.clear();mon.setCursorPos(math.max(1,math.floor((w-#header)/2)+1),1);mon.write(header:sub(1,w))
   local lines=U.wrap(body,w);for i=1,math.min(#lines,h-2)do mon.setCursorPos(1,i+2);mon.write(lines[i])end
  end)
 end
 while true do
  local s,err=r.call("state")
  if not s then if last~="offline" then ui.busy("Sala desconectada",err);last="offline"end
  else
   if role=="projector" and s.id and s.phase~="registration" and s.speech and s.speech.kind=="opening" and opened~=s.id then opened=s.id;ui.gavel(false)end
   if s.publication and not s.published and not s.verdict and animated~=s.id then animated=s.id;ui.gavel(true)end
   local signature=tostring(s.id)..":"..tostring(s.revision)..":"..tostring(s.speech and s.speech.id)..":"..tostring(s.published)..":"..tostring(s.verdict~=nil)..":"..tostring(s.replay)
   if last~=signature then page=1;lastPage=C.now()
   elseif role=="projector" and C.now()-lastPage>8500 then page=page+1;lastPage=C.now()
   else end
   if last~=signature or role=="projector" and C.now()-lastPage<500 then
    if role=="projector" then ui.public(s,page)else ui.verdict(s,c.slot)end;fallback(s);last=signature
   end
  end
  sleep(2)
 end
end
return M
]=],
  court_common = [=[
local M={}
M.VERSION="3.0-beta.2"
M.MAX_DEFENDANTS=10
M.MAX_TEXT=4000
M.MAX_FACTS=16000
M.PALETTE={0x79B9FF,0xC5A0FF,0xF4B77A,0x65D5CA,0xE6A4CC,0xB6CF88,0x8DABEF,0xF0ADB0,0xCABA8C,0x90C9E9}
function M.now()return os.epoch("utc")end
function M.trim(s)return type(s)=="string" and s:match("^%s*(.-)%s*$") or "" end
function M.text(s,max,min) if type(s)~="string" or #s>(max or M.MAX_TEXT) or #M.trim(s)<(min or 1) then return nil end;return s end
function M.copy(t) return textutils.unserializeJSON(textutils.serializeJSON(t)) end
function M.read(path)
 if not fs.exists(path) then return nil end
 local f=fs.open(path,"r");if not f then return nil end
 local s=f.readAll();f.close();local ok,v=pcall(textutils.unserializeJSON,s);if ok and type(v)=="table" then return v end
end
-- Temp then backup then replace. Readers choose newest valid revision if interrupted.
function M.write(path,value)
 local tmp=path..".tmp";local bak=path..".bak"
 local f,e=fs.open(tmp,"w");if not f then error("No se puede guardar: "..tostring(e))end
 local ok,err=pcall(function()f.write(textutils.serializeJSON(value));f.close()end)
 if not ok then pcall(f.close);error(err)end
 if not M.read(tmp) then error("Archivo temporal invalido: "..path) end
 if fs.exists(bak) then fs.delete(bak) end
 if fs.exists(path) then fs.move(path,bak)end
 fs.move(tmp,path)
end
function M.recover(path)
 local best
 for _,p in ipairs({path,path..".tmp",path..".bak"}) do local v=M.read(p);if v and (not best or (v.revision or 0)>(best.revision or 0)) then best=v end end
 return best
end
function M.config(role)
 local name="aicourt3_"..role..".json";local c=M.recover(name)
 if not c then c={};print("AI COURT 3.0 - "..role);write("Sala (ej. supremo): ");c.room=M.trim(read())
  if not c.room:match("^[%w_-]+$") or #c.room>40 then error("ID de sala invalido")end
  if role=="server" or role=="judge" then
   print("Clave maestra compartida entre servidor y juez (minimo 32 caracteres aleatorios):")
   c.secret=M.trim(read("*"));if #c.secret<32 then error("Clave demasiado corta. Genera una clave aleatoria de 32+ caracteres fuera de Minecraft.") end
  elseif role=="projector" then
   print("Codigo de proyector (del panel de conexiones del juez):");c.secret=M.trim(read("*"))
  else
   write("Numero de estrado (1-10): ");c.slot=tonumber(read());if not c.slot or c.slot%1~=0 or c.slot<1 or c.slot>10 then error("Estrado invalido")end
   if role~="verdict" then write("ID numerico del juicio: ");c.trial=tonumber(read());if not c.trial or c.trial%1~=0 or c.trial<1 then error("ID invalido")end end
   print("Codigo de acceso (en el panel de conexiones del juez):");c.secret=M.trim(read("*"))
  end
  assert(type(c.secret)=="string" and #c.secret>=32,"Codigo invalido")
  M.write(name,c)
 end
 assert(type(c.room)=="string" and c.room:match("^[%w_-]+$") and type(c.secret)=="string" and #c.secret>=32,"Configuracion invalida: "..name)
 return c,name
end
function M.route(role,c)
 if role=="judge" then return "admin" end
 if role=="projector" then return "projector" end
 if role=="verdict" then return "verdict:"..c.slot end
 return role..":"..c.trial..":"..c.slot
end
function M.openNet()
 local modem=peripheral.find("modem");assert(modem,"Conecta un modem al ordenador")
 rednet.open(peripheral.getName(modem))
end
function M.protocol(room)return "aicourt3_"..room end
function M.id(n)return string.format("%06d",n)end
function M.label(phase)
 local labels={registration="COMPARECENCIA",opening="APERTURA",initial="DECLARACIONES INICIALES",defense="ALEGATOS INICIALES",hearing="INTERROGATORIO Y DEBATE",closing="ALEGATOS FINALES",last="ULTIMA PALABRA",deliberation="DELIBERACION",review="AUDITORIA",final="SENTENCIA DEFINITIVA",suspended="AUDIENCIA SUSPENDIDA"}
 return labels[phase] or tostring(phase or "ESPERANDO")
end
return M
]=],
  court_crypto = [=[
-- SHA-256 / HMAC-SHA256 with CC:Tweaked bit32. No external dependencies.
local M={}
local B=bit32
assert(B,"AI Court necesita bit32 (CC:Tweaked)")
local K={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
local function pack(n) return string.char(B.rshift(n,24),B.band(B.rshift(n,16),255),B.band(B.rshift(n,8),255),B.band(n,255)) end
local function add(...) local s=0; for i=1,select("#",...) do s=(s+select(i,...))%4294967296 end;return s end
function M.sha(s)
 local len=#s*8; s=s..string.char(128)..string.rep("\0",(55-#s)%64)..pack(math.floor(len/4294967296))..pack(len%4294967296)
 local H={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
 for off=1,#s,64 do
  if off>1 and (off-1)%16384==0 and sleep then sleep(0)end
  local W={}
  for i=0,15 do local a,b,c,d=s:byte(off+i*4,off+i*4+3);W[i]=a*16777216+b*65536+c*256+d end
  for i=16,63 do local x,y=W[i-15],W[i-2];W[i]=add(W[i-16],B.bxor(B.rrotate(x,7),B.rrotate(x,18),B.rshift(x,3)),W[i-7],B.bxor(B.rrotate(y,17),B.rrotate(y,19),B.rshift(y,10))) end
  local a,b,c,d,e,f,g,h=table.unpack(H)
  for i=0,63 do
   local t1=add(h,B.bxor(B.rrotate(e,6),B.rrotate(e,11),B.rrotate(e,25)),B.bxor(B.band(e,f),B.band(B.bnot(e),g)),K[i+1],W[i])
   local t2=add(B.bxor(B.rrotate(a,2),B.rrotate(a,13),B.rrotate(a,22)),B.bxor(B.band(a,b),B.band(a,c),B.band(b,c)))
   h,g,f,e,d,c,b,a=g,f,e,add(d,t1),c,b,a,add(t1,t2)
  end
  local w={a,b,c,d,e,f,g,h};for i=1,8 do H[i]=add(H[i],w[i]) end
 end
 local out={};for i=1,8 do out[i]=pack(H[i]) end;return table.concat(out)
end
function M.hex(s) return (s:gsub(".",function(c)return string.format("%02x",c:byte())end)) end
function M.unhex(s) if type(s)~="string" or #s%2~=0 or s:find("[^0-9a-f]") then return nil end; return (s:gsub("..",function(x)return string.char(tonumber(x,16))end)) end
function M.hmac(k,msg)
 if #k>64 then k=M.sha(k) end;k=k..string.rep("\0",64-#k)
 local a,b={},{};for i=1,64 do local x=k:byte(i);a[i]=string.char(B.bxor(x,0x36));b[i]=string.char(B.bxor(x,0x5c)) end
 return M.sha(table.concat(b)..M.sha(table.concat(a)..msg))
end
function M.equal(a,b) if type(a)~="string" or type(b)~="string" or #a~=#b then return false end;local d=0;for i=1,#a do d=B.bor(d,B.bxor(a:byte(i),b:byte(i)))end;return d==0 end
function M.routeKey(master,room,route) return M.hex(M.hmac(master,"aicourt3/route/"..room.."/"..route)) end
-- Independent keys, HMAC counter stream and encrypt-then-MAC.
-- Nonce uniqueness is required; application uses a per-boot counter and epoch.
function M.crypt(key,nonce,data)
 local enc=M.hmac(key,"aicourt3/encryption");local out={}
 for i=1,#data,32 do if i>1 and (i-1)%4096==0 and sleep then sleep(0)end;local ks=M.hmac(enc,nonce..":"..tostring(math.floor((i-1)/32)))
  local block={};for j=0,math.min(31,#data-i) do block[j+1]=string.char(B.bxor(data:byte(i+j),ks:byte(j+1)))end
  out[#out+1]=table.concat(block)
 end;return table.concat(out)
end
function M.tag(key,header,cipher) return M.hex(M.hmac(M.hmac(key,"aicourt3/authentication"),header.."|"..cipher)) end
return M
]=],
  court_net = [=[
local C=require("court_common")
local X=require("court_crypto")
local M={}
local serial=0
local boot=tostring(C.now())..":"..tostring(os.getComputerID())..":"..tostring(math.random(1,2147483647))
local seen={}
local function nonce()
 serial=serial+1;return boot..":"..serial..":"..C.now()
end
local function header(p) return table.concat({p.v,p.room,p.route,p.from,p.to,p.time,p.nonce},"|") end
function M.seal(room,route,key,to,body)
 local p={v=3,room=room,route=route,from=os.getComputerID(),to=to,time=C.now(),nonce=nonce()}
 local raw=textutils.serializeJSON(body);assert(#raw<=60000,"Mensaje demasiado grande")
 p.data=X.hex(X.crypt(key,p.nonce,raw));p.mac=X.tag(key,header(p),p.data);return p
end
function M.open(p,room,key,sender)
 if type(p)~="table" or p.v~=3 or p.room~=room or p.from~=sender or p.to~=os.getComputerID() or
 type(p.route)~="string" or #p.route>64 or not p.route:match("^[%w_:]+$") or type(p.time)~="number" or math.abs(C.now()-p.time)>120000 or
 type(p.nonce)~="string" or #p.nonce>140 or not p.nonce:match("^[%d:]+$") or type(p.data)~="string" or #p.data>120000 or type(p.mac)~="string" then return nil end
 if not X.equal(p.mac,X.tag(key,header(p),p.data)) then return nil end
 local replay=p.route..":"..p.nonce
 if seen[replay] then return nil end
 local data=X.unhex(p.data);if not data then return nil end
 local ok,body=pcall(textutils.unserializeJSON,X.crypt(key,p.nonce,data));if not ok or type(body)~="table" then return nil end
 seen[replay]=C.now()
 for k,t in pairs(seen)do if C.now()-t>120000 then seen[k]=nil end end
 return body
end
function M.key(master,room,route) return route=="admin" and master or X.routeKey(master,room,route) end
function M.client(c,role)
 C.openNet()
 local route=C.route(role,c);local proto=C.protocol(c.room);local sid=nil
 local obj={}
 local cachedState, stateToken
 local function discover()
  -- Discover every host in this room, then authenticate a read-only probe.
  for attempt=1,3 do
   local candidates={rednet.lookup(proto)}
   local requests={}
   for _,id in ipairs(candidates) do
    if type(id)=="number" then
     local req=nonce();requests[id]=req
     rednet.send(id,M.seal(c.room,route,c.secret,id,{request=req,op="discover",args={}}),proto)
    end
   end
   local deadline=C.now()+3000
   while next(requests) and C.now()<deadline do
    local id,msg=rednet.receive(proto,math.max(0.05,(deadline-C.now())/1000))
    if not id then break end
    if requests[id] and type(msg)=="table" and msg.route==route then
     local body=M.open(msg,c.room,c.secret,id)
     if body and body.request==requests[id] and body.ok and type(body.value)=="table" and body.value.service=="court3_server" then
      cachedState=nil;stateToken=nil;return id
     end
    end
   end
   if attempt<3 then sleep(0.5) end
  end
 end
 function obj.call(op,args,timeout)
  if not sid then sid=discover() end
  if not sid then return nil,"Servidor judicial no encontrado o codigo incorrecto. Sala: "..c.room end
  local req=nonce();args=args or {};if op=="state" then args.stateToken=stateToken end;local p=M.seal(c.room,route,c.secret,sid,{request=req,op=op,args=args})
  rednet.send(sid,p,proto)
  local endTime=C.now()+(timeout or 15)*1000
  while C.now()<endTime do
   local id,msg=rednet.receive(proto,math.max(0.05,(endTime-C.now())/1000))
   if not id then break end
   if id==sid and type(msg)=="table" and msg.route==route then
    local body=M.open(msg,c.room,c.secret,id)
    if body and body.request==req then if body.ok then
      if op=="state" then
       if body.value.unchanged and cachedState then return cachedState end
       cachedState=body.value;stateToken=body.value.stateToken
      end
      return body.value else return nil,body.error or "Operacion rechazada"end end
   end
  end
  sid=nil;return nil,"Sin respuesta autenticada. Comprueba sala, codigo y servidor."
 end
 return obj
end
return M
]=],
  court_ui = [=[
local C=require("court_common")
local U={}
U.colors={bg=0x0B1422,panel=0x142436,edge=0x2D4156,gold=0xE2BB75,white=0xF5F5EF,muted=0x9EADBD,good=0x53D79B,bad=0xF47D7D,amber=0xE6B967}
local P=U.colors
local function rgb(c)return math.floor(c/65536)%256,math.floor(c/256)%256,c%256 end
local function wrap(str,n)
 local out={}
 for para in (tostring(str or "").."\n"):gmatch("(.-)\n") do
  local line=""
  for word in para:gmatch("%S+")do
   while #word>n do if #line>0 then out[#out+1]=line;line=""end;out[#out+1]=word:sub(1,n);word=word:sub(n+1)end
   if #line+#word+1>n and #line>0 then out[#out+1]=line;line=word else line=line..(#line>0 and " " or "")..word end
  end
  out[#out+1]=line
 end
 return out
end
U.wrap=wrap
local function native(title,sub)
 term.setBackgroundColor(colors.black);term.setTextColor(colors.white);term.clear();term.setCursorPos(1,1)
 term.setTextColor(colors.yellow);print(title);term.setTextColor(colors.lightGray);print(sub or "");term.setTextColor(colors.white)
end
local function speaker(s,p)
 if not s then return "TRIBUNAL",P.gold end
 local n=s.slot or 0
 if s.role=="lawyer" then return "ABOGADO "..n,C.PALETTE[n] or P.gold end
 if s.role=="defendant" then return "ACUSADO "..n.." / "..(p[n] and p[n].name or ""),P.white end
 if s.role=="assistant" then return "AYUDANTE "..n,C.PALETTE[n] or P.muted end
 return "JUEZ",P.gold
end
function U.new(role,c)
 local self={role=role,hit={},last=nil,font="SansSerif"}
 local gpu=peripheral.find("directgpu")
 if gpu then
  local ok,err=pcall(function()
   self.gpu=gpu;local ids=gpu.listDisplays()
   self.id=tonumber(c.gpu_display) or (ids and ids[1]) or gpu.autoDetectAndCreateDisplay(1.0)
   local inf=gpu.getDisplayInfo(self.id)
   self.scale=math.min(inf.pixelWidth/900,inf.pixelHeight/500)
   assert(self.scale>0,"Resolucion invalida")
   self.ox=math.floor((inf.pixelWidth-900*self.scale)/2);self.oy=math.floor((inf.pixelHeight-500*self.scale)/2)
   pcall(gpu.enableMouseEvents,self.id,true,false)
  end)
  if not ok then self.gpu=nil;print("DirectGPU no disponible: "..tostring(err))end
 end
 function self.rect(x,y,w,h,col)
  self.gpu.fillRect(self.id,self.ox+math.floor(x*self.scale),self.oy+math.floor(y*self.scale),math.max(1,math.floor(w*self.scale)),math.max(1,math.floor(h*self.scale)),rgb(col))
 end
 -- drawText takes the RGB triplet before its three font arguments.
 function self.text(x,y,t,col,size,bold)
  local r,g,b=rgb(col);self.gpu.drawText(self.id,tostring(t or ""),self.ox+math.floor(x*self.scale),self.oy+math.floor(y*self.scale),r,g,b,self.font,math.max(7,math.floor((size or 19)*self.scale)),bold and "bold" or "plain")
 end
 function self.lines(x,y,lines,limit,col,size,dy,start)
  start=start or 1
  for i=start,math.min(#lines,start+limit-1)do self.text(x,y+(i-start)*dy,lines[i],col,size)end
 end
 function self.base(kicker,title,sub)
  self.gpu.clear(self.id,rgb(P.bg));self.rect(0,0,900,6,P.gold)
  self.text(28,27,"AI COURT  /  "..kicker,P.gold,17,true)
  self.text(28,75,title:sub(1,50),P.white,30,true)
  self.text(28,109,(sub or ""):sub(1,95),P.muted,17)
  self.rect(28,131,844,1,P.edge)
  self.rect(28,464,844,1,P.edge);self.text(28,485,"TRIBUNAL DIGITAL   |   VERSION 3.0",P.muted,14)
  self.hit={}
 end
 function self.button(x,y,w,h,id,label,detail)
  self.rect(x,y,w,h,P.panel);self.rect(x,y,3,h,P.gold);self.text(x+13,y+23,label:sub(1,33),P.white,19,true)
  if detail then self.text(x+13,y+44,detail:sub(1,48),P.muted,14)end
  self.hit[#self.hit+1]={x=x,y=y,w=w,h=h,id=id}
 end
 function self.render(fn)
  if not self.gpu then return false end
  local ok,err=pcall(function()fn();self.gpu.updateDisplay(self.id)end)
  if not ok then self.gpu=nil;print("DirectGPU: "..tostring(err)..". Modo terminal.")end
  return ok
 end
 function self.choose(title,sub,actions,timeout)
  local page=1
  while true do
   local count=math.ceil(#actions/8);if count<1 then count=1 end
   local first=(page-1)*8+1;local last=math.min(#actions,first+7)
   local signature=title..(sub or "")..page..textutils.serializeJSON(actions)
   if self.last~=signature then
    native(title,sub)
    for i=first,last do print((i-first+1)..". "..actions[i].label)end
    print("[N/P] Pagina  [0] Volver")
    self.render(function()
     self.base(role:upper(),title,sub)
     for i=first,last do local j=i-first;self.button(28+(j%2)*428,145+math.floor(j/2)*68,416,60,actions[i].id,(j+1)..". "..actions[i].label,actions[i].detail)end
     self.button(28,421,264,36,"__back","0  Volver")
     self.button(320,421,264,36,"__prev","P  Anterior")
     self.button(608,421,264,36,"__next","N  Siguiente")
    end)
    self.last=signature
   end
   local timer=timeout and os.startTimer(timeout)
   local selected
   repeat
    local ev,a,b,x,y=os.pullEvent()
    if ev=="timer" and a==timer then return nil,"refresh"end
    if ev=="char" then
     if a=="0" then selected="__back" elseif a:lower()=="n" then selected="__next" elseif a:lower()=="p" then selected="__prev"
     else local j=tonumber(a);if j and j>=1 and j<=8 and first+j-1<=last then selected=actions[first+j-1].id end end
    elseif ev=="directgpu_mouse" and self.gpu and a==self.id and b=="mouse_click" then
     x=(x-self.ox)/self.scale;y=(y-self.oy)/self.scale
     for _,h in ipairs(self.hit)do if x>=h.x and x<h.x+h.w and y>=h.y and y<h.y+h.h then selected=h.id;break end end
    end
   until selected
   if timer then os.cancelTimer(timer)end
   if selected=="__next" then page=math.min(count,page+1)elseif selected=="__prev" then page=math.max(1,page-1)
   else self.last=nil;if selected=="__back" then return nil,"back"end;return selected end
   self.last=nil
  end
 end
 function self.prompt(title,sub,initial)
  self.last=nil;native(title,sub)
  if not self.gpu then write("> ");return C.trim(read(nil,nil,nil,initial))end
  local value=initial or "";local function redraw()
   if not self.gpu then native(title,sub);print(value);return end
   self.render(function()
    self.base("ENTRADA DE TEXTO",title,"Enter para enviar  /  Retroceso para editar")
    self.rect(28,148,844,150,P.panel);self.lines(46,174,wrap(sub or "",76),6,P.white,19,23)
    self.rect(28,310,844,135,P.panel);self.rect(28,310,4,135,P.gold)
    local ls=wrap(value.."|",76);self.lines(45,337,ls,4,P.white,19,24,math.max(1,#ls-3));self.text(46,432,#value.." caracteres",P.muted,14)
   end)
  end
  redraw()
  while true do
   local e,a=os.pullEvent()
   if e=="char" or e=="paste" then value=(value..a):sub(1,16000);redraw()
   elseif e=="key" and a==keys.backspace then value=value:sub(1,-2);redraw()
   elseif e=="key" and a==keys.enter then return C.trim(value) end
  end
 end
 function self.view(title,str)
  local lines=wrap(str,75);local page=1;local max=math.max(1,math.ceil(#lines/11))
  repeat
   self.last=nil;native(title,"Pagina "..page.."/"..max)
   for i=(page-1)*11+1,math.min(#lines,page*11)do print(lines[i])end
   print("N / P / 0")
   self.render(function()self.base("DOCUMENTO",title,"Pagina "..page.." / "..max);self.rect(28,146,844,280,P.panel);self.lines(44,169,lines,11,P.white,19,23,(page-1)*11+1);self.text(30,450,"N siguiente     P anterior     0 volver",P.gold,16)end)
   local _,k=os.pullEvent("char")
   if k=="0" then break elseif k:lower()=="n" then page=math.min(max,page+1)elseif k:lower()=="p" then page=math.max(1,page-1)end
  until false
  self.last=nil
 end
 function self.notice(title,msg)self.view(title,tostring(msg or ""))end
 function self.busy(title,msg)self.last=nil;native(title,msg);self.render(function()self.base("PROCESANDO",title,msg);self.rect(28,155,844,205,P.panel);self.lines(48,201,wrap(msg,65),6,P.white,24,34)end)end
 function self.public(s,page)
  if s.empty then self.busy("Sala preparada","Esperando expediente.");return end
  local speech=s.speech or {};local who,col=speaker(speech,s.participants or {})
  local text=speech.text or "";if s.publication and not s.published and not s.verdict then who="TRIBUNAL";col=P.gold;text="Sentencia aprobada. Preparando lectura solemne." end
  local source=s.source and not s.publication and s.source or nil
  local maxLines=10;local lines=wrap(text,source and 43 or 70);local max=math.max(1,math.ceil(#lines/maxLines))
  page=(page-1)%max+1
  native(who,C.label(s.phase));print(text);if source then print("\nFUENTE: "..source.title.."\n"..source.url)end
  self.render(function()
   self.base(s.replay and "ARCHIVO / REPRODUCCION" or "AUDIENCIA PUBLICA","#"..C.id(s.id).."  "..s.title,C.label(s.phase))
   self.rect(28,146,source and 530 or 844,302,P.panel);self.rect(28,146,4,302,col)
   self.text(44,174,who,col,22,true);self.lines(44,204,lines,maxLines,P.white,19,23,(page-1)*maxLines+1)
   self.text(44,439,"ACTA "..tostring(speech.id or "-").."  |  "..page.."/"..max,P.muted,13)
   if source then
    self.rect(572,146,300,302,0x1D3044);self.text(586,174,"REFERENCIA EXTERNA",P.gold,17,true)
    self.lines(586,202,wrap(source.title,28),3,P.white,18,21)
    self.lines(586,272,wrap(source.excerpt,32),6,P.muted,16,19)
    self.text(586,406,(source.url:match("^https://([^/]+)") or source.publisher):sub(1,29),P.gold,15);self.text(586,432,"No acredita hechos del acusado",P.muted,13)
   end
  end)
 end
 function self.verdict(s,slot)
  local p=s.participants and s.participants[slot];local v=s.verdict
  local label,col="ESTRADO PREPARADO",P.muted
  if p then label,col="EN PROCESO",P.gold end
  if v then if v.outcome=="absolved" then label,col="ABSUELTO",P.good elseif v.outcome=="convicted" then label,col="CONDENADO",P.bad else label,col="INDETERMINADO",P.amber end end
  local name=p and p.name or "Sin participante"
  native("ESTRADO "..slot,name);print(label);if v then print(v.reason)end
  self.render(function()
   self.base("VEREDICTO INDIVIDUAL","ESTRADO "..slot,name)
   self.rect(28,149,844,293,P.panel);self.rect(28,149,844,8,col);self.text(52,220,label,col,51,true)
   self.lines(52,270,wrap(v and v.reason or (s.id and C.label(s.phase) or "Esperando juicio"),76),6,P.white,19,25)
  end)
 end
 function self.gavel(final)
  local sp=peripheral.find("speaker")
  for i=0,9 do
   local a=-1.05+1.05*i/9
   self.render(function()
    self.base("CEREMONIA",final and "LECTURA DE SENTENCIA" or "APERTURA DE SESION","Tribunal digital")
    self.rect(300,390,300,27,0xAC8355);self.rect(323,374,254,16,0xD6B77D)
    local function line(x1,y1,x2,y2,col,w)
     local r,g,b=rgb(col);for d=-w,w,2 do self.gpu.drawLine(self.id,self.ox+math.floor(x1*self.scale),self.oy+math.floor((y1+d)*self.scale),self.ox+math.floor(x2*self.scale),self.oy+math.floor((y2+d)*self.scale),r,g,b)end
    end
    local x=670-214*math.cos(a);local y=335+214*math.sin(a)
    line(670,335,x,y,0xC69B64,8);line(x-35*math.sin(a),y-35*math.cos(a),x+35*math.sin(a),y+35*math.cos(a),P.gold,22)
   end)
   sleep(.09)
  end
  if sp then pcall(sp.playSound,"minecraft:block.wood.place",2,0.65)end
  sleep(.3);self.last=nil
 end
 return self
end
return U
]=],
}

-- Instalador integrado: solo genera los modulos internos que necesita este terminal.
-- No modifica los expedientes, la configuracion ni las claves existentes.
local root = "/.aicourt3_modules/3.0-beta.2"
local env = _ENV
assert(package and package.preload and package.loaded, "Ejecuta este script desde la shell de CC:Tweaked")
if not fs.exists(root) then fs.makeDir(root) end
local function readModule(path)
  if not fs.exists(path) then return nil end
  local h = fs.open(path, "r")
  if not h then return nil end
  local contents = h.readAll()
  h.close()
  return contents
end
for name, source in pairs(bundled) do
  local path = root .. "/" .. name .. ".lua"
  if readModule(path) ~= source then
    local tmp = path .. ".tmp"
    local h, err = fs.open(tmp, "w")
    assert(h, "No se puede instalar " .. name .. ": " .. tostring(err))
    h.write(source)
    h.close()
    assert(readModule(tmp) == source, "Fallo al comprobar " .. name)
    if fs.exists(path) then fs.delete(path) end
    fs.move(tmp, path)
  end
  local modulePath = path
  package.loaded[name] = nil
  package.preload[name] = function()
    local contents = assert(readModule(modulePath), "Falta modulo: " .. modulePath)
    local f, err = load(contents, "@" .. modulePath, "t", env)
    assert(f, err)
    return f()
  end
end
-- APPLICATION ENTRY POINT
require("court_client").run("defendant")
