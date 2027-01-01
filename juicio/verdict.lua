-- AI COURT 3.0 beta.3 | verdict
-- Pantalla individual de sentencia: asignacion automatica por ordenador.
-- Copia solo este archivo al ordenador correspondiente. Ejecuta verdict desde la shell.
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
 while true do
  local ok,err=pcall(function()
   local s=rpc("state")
   if s.waiting or s.empty then
    local selected=ui.choose("Esperando comparecencia",s.message or "Aun no hay juicio",{{id="config",label="Cambiar nombre / sala"}},3)
    if selected=="config" then
     for _,p in ipairs({path,path..".bak",path..".tmp"})do if fs.exists(p) then fs.delete(p)end end
     error("EXIT_COURT",0)
    end
    return
   end
   local opts={};local function add(id,label,detail)opts[#opts+1]={id=id,label=label,detail=detail}end
   if s.pending then add("answer","Responder al juez","Pregunta pendiente #"..s.pending.id);add("silence","Guardar silencio","Sin inferir culpabilidad")end
   if s.phase~="final" and s.phase~="suspended" then
    if s.phase~="registration" then add("request","Intervenir en el juicio","Solicitudes, opiniones, objeciones")end
    if s.self.helper then add("team","Mensaje privado de equipo")end
    if s.self.lawyer=="private" then add("consult","Consultar a abogado IA","Privado")end
   elseif s.phase=="final" and s.verdict then add("verdict","Ver resultado y fundamentos");add("appeal","Impugnar sentencia");if #(s.appeals or {})>0 then add("appeals","Revisiones de impugnacion")end end
   add("act","Consultar el acta");add("rules","Normas del juicio");add("sources","Fuentes consultadas");add("team_view","Buzon privado");add("public","Ultima intervencion");add("config","Cambiar nombre / sala")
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
   if tostring(err):find("Servidor",1,true) then ui.busy("Reconectando",tostring(err));sleep(2)else ui.notice("Operacion detenida",err)end
  end
 end
end
function M.screen(role,opts)
 opts=opts or {};local c=opts.config or C.config(role);local r=N.client(c,role);local ui=opts.ui or U.new(role,c)
 local last,animated,opened,page=nil,nil,nil,1;local lastPage=0
 local mon=opts.monitor or peripheral.find("monitor")
 local function fallback(s)
  if not mon or ui.gpu then return end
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
  if not s then if last~="offline" then ui.busy("Sala desconectada",err);fallback({});last="offline"end
  elseif s.waiting or role=="verdict" and not c.slot then if last~="waiting" then ui.busy("Esperando conexion",s.message or "Esperando estrado");fallback({});last="waiting"end
  else
   if role=="projector" and s.id and s.phase~="registration" and s.speech and s.speech.kind=="opening" and opened~=s.id then opened=s.id;ui.gavel(false)end
   if role=="projector" and s.publication and not s.published and not s.verdict and animated~=s.id then animated=s.id;ui.gavel(true)end
   local signature=tostring(s.id)..":"..tostring(s.revision)..":"..tostring(s.speech and s.speech.id)..":"..tostring(s.published)..":"..tostring(s.verdict~=nil)..":"..tostring(s.replay)..":"..tostring(c.slot)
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
M.VERSION="3.0-beta.3"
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
 local path="aicourt3_"..role..".json";local c=M.recover(path) or {};local changed=c.version~=3
 -- Preserve the server database room, but discard legacy client routing from beta 1/2.
 if changed and role~="server" then c.room=nil;c.trial=nil;if role~="verdict" then c.slot=nil end end
 if role=="server" and not c.room then
  write("Nombre de sala (Enter = tribunal): ");c.room=M.trim(read());if c.room=="" then c.room="tribunal" end
 end
 if role=="defendant" or role=="assistant" then
  if not c.name or c.name=="" then
   repeat write("Tu nombre de jugador: ");c.name=M.trim(read(nil,nil,nil,os.getComputerLabel and os.getComputerLabel() or nil)) until #c.name>0 and #c.name<=40
   changed=true
  end
 end
 if c.room then assert(c.room:match("^[%w_-]+$") and #c.room<=40,"Sala invalida")end
 if c.secret then c.secret=nil;changed=true end
 if changed then c.version=3;c.revision=(c.revision or 0)+1;M.write(path,c)end
 return c,path
end
function M.route(role,c)
 if role=="judge" then return "admin" end
 if role=="projector" then return "projector" end
 return "terminal:"..role
end
function M.openNet()
 local count=0
 if peripheral.getNames then
  for _,name in ipairs(peripheral.getNames())do
   if peripheral.getType(name)=="modem" or peripheral.hasType and peripheral.hasType(name,"modem") then
    if pcall(rednet.open,name) then count=count+1 end
   end
  end
 else local modem=peripheral.find("modem");if modem then rednet.open(peripheral.getName(modem));count=1 end end
 assert(count>0,"Conecta un modem al ordenador")
end
function M.protocol(room)return "aicourt3_"..room end
function M.id(n)return string.format("%06d",n)end
function M.label(phase)
 local labels={registration="COMPARECENCIA",opening="APERTURA",initial="DECLARACIONES INICIALES",defense="ALEGATOS INICIALES",hearing="INTERROGATORIO Y DEBATE",closing="ALEGATOS FINALES",last="ULTIMA PALABRA",deliberation="DELIBERACION",review="AUDITORIA",final="SENTENCIA DEFINITIVA",suspended="AUDIENCIA SUSPENDIDA"}
 return labels[phase] or tostring(phase or "ESPERANDO")
end
return M
]=],
  court_net = [=[
local C=require("court_common")
local M={DISCOVERY="aicourt3_discovery_beta3"}
local serial=0
local boot=tostring(C.now())..":"..tostring(os.getComputerID())..":"..tostring(math.random(1,2147483647))
local seen={}
local function nonce() serial=serial+1;return boot..":"..serial..":"..C.now() end
-- This is intentionally a trusted-network protocol, not authentication/encryption.
function M.seal(room,route,to,body)
 local raw=textutils.serializeJSON(body);assert(#raw<=60000,"Mensaje demasiado grande")
 return {v=4,room=room,route=route,from=os.getComputerID(),to=to,time=C.now(),nonce=nonce(),data=raw}
end
function M.open(p,room,sender)
 if type(p)~="table" or p.v~=4 or p.room~=room or p.from~=sender or p.to~=os.getComputerID() or
 type(p.route)~="string" or #p.route>64 or not p.route:match("^[%w_:]+$") or type(p.time)~="number" or math.abs(C.now()-p.time)>120000 or
 type(p.nonce)~="string" or #p.nonce>140 or not p.nonce:match("^[%d:]+$") or type(p.data)~="string" or #p.data>60000 then return nil end
 local key=sender..":"..p.route..":"..p.nonce
 if seen[key] then return nil end
 local ok,body=pcall(textutils.unserializeJSON,p.data);if not ok or type(body)~="table" then return nil end
 seen[key]=C.now();for k,t in pairs(seen)do if C.now()-t>120000 then seen[k]=nil end end
 return body
end
function M.client(c,role)
 C.openNet()
 local route=C.route(role,c);local sid,room=nil,nil;local obj={}
 local cached,token
 local function discover()
  local challenge=nonce()
  rednet.broadcast({v=4,discovery=true,room=c.room,challenge=challenge},M.DISCOVERY)
  local deadline=C.now()+1800;local found={}
  while C.now()<deadline do
   local id,msg=rednet.receive(M.DISCOVERY,math.max(.05,(deadline-C.now())/1000))
   if not id then break end
   if type(msg)=="table" and msg.v==4 and msg.discoveryReply and msg.challenge==challenge and msg.service=="court3_server" and type(msg.room)=="string" and msg.room:match("^[%w_-]+$") and (not c.room or c.room==msg.room) then found[id]=msg.room end
  end
  local id,r=next(found)
  if not id then return nil,"Servidor judicial no encontrado; buscando automaticamente..." end
  if next(found,id) then return nil,"Hay varias salas. Configura room en el JSON local para elegir una." end
  sid,room=id,r;c.room=r;return true
 end
 function obj.call(op,args,timeout)
  if not sid then local ok,e=discover();if not ok then return nil,e end end
  local req=nonce();args=args or {};args._name=c.name;args._trial=c.trial;args._slot=c.slot
  if op=="state" then args.stateToken=token end
  rednet.send(sid,M.seal(room,route,sid,{request=req,op=op,args=args}),C.protocol(room))
  local deadline=C.now()+(timeout or 8)*1000
  while C.now()<deadline do
   local id,msg=rednet.receive(C.protocol(room),math.max(.05,(deadline-C.now())/1000))
   if not id then break end
   if id==sid and type(msg)=="table" and msg.route==route then
    -- Parallel RPCs can see the same Rednet event: check correlation before consuming its nonce.
    local ok,preview=pcall(textutils.unserializeJSON,msg.data or "")
    if ok and type(preview)=="table" and preview.request==req then
     local b=M.open(msg,room,id)
     if b then
      if not b.ok then return nil,b.error or "Operacion rechazada" end
      local v=b.value
      if op=="state" then
       if v.unchanged and cached then return cached end
       cached=v;token=v.stateToken
       if role~="judge" and role~="projector" then c.trial=v.id;c.slot=v._slot or c.slot end
      end
      return v
     end
    end
   end
  end
  sid=nil;cached=nil;token=nil;return nil,"Servidor sin respuesta; reconectando automaticamente."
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
function U.new(role,c,opts)
 opts=opts or {}
 local self={role=role,hit={},last=nil,font="SansSerif"}
 local gpu=peripheral.find("directgpu")
 local function log(err)
  self.error=tostring(err);local f=fs.open("aicourt3_gpu_error.txt","a");if f then f.writeLine(role..": "..self.error);f.close()end
  if not opts.silent then print("DirectGPU: "..self.error)end
 end
 local function nativeScreen(title,sub)if not opts.silent then native(title,sub)end end
 if gpu then
  local ok,err=pcall(function()
   self.gpu=gpu
   local world=role=="projector" or role=="verdict"
   local wanted=world and tonumber(c.projector_display) or tonumber(c.gpu_display)
   for _,id in pairs(gpu.listDisplays() or {})do
    local inf=gpu.getDisplayInfo(id)
    -- DirectGPU 1.0.25 GUI/map displays have the off-world Y sentinel.
    local isWorld=type(inf.y)=="number" and inf.y>-100000
    if id~=opts.exclude and ((world and isWorld) or (not world and inf.y and not isWorld)) then
     if not self.id or id==wanted then self.id=id end
    end
   end
   if not self.id then
    if world then self.id=gpu.autoDetectAndCreateDisplay(1.0)
    elseif gpu.createDisplay then self.id=gpu.createDisplay("gui",900,500)
    else self.id=(gpu.listDisplays() or {})[1]end
   end
   assert(type(self.id)=="number" and self.id>=0 and self.id~=opts.exclude,"No hay pantalla independiente")
   local inf=gpu.getDisplayInfo(self.id)
   if world then assert(not inf.y or inf.y>-100000,"La pantalla publica no puede usar la GUI privada")end
   self.scale=math.min(inf.pixelWidth/900,inf.pixelHeight/500)
   assert(self.scale>0,"Resolucion invalida")
   self.ox=math.floor((inf.pixelWidth-900*self.scale)/2);self.oy=math.floor((inf.pixelHeight-500*self.scale)/2)
   if not world then pcall(gpu.enableMouseEvents,self.id,true,false)end
  end)
  if not ok then self.gpu=nil;log(err)end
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
  if not ok then self.gpu=nil;log(err)end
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
 function self.busy(title,msg)self.last=nil;nativeScreen(title,msg);self.render(function()self.base("PROCESANDO",title,msg);self.rect(28,155,844,205,P.panel);self.lines(48,201,wrap(msg,65),6,P.white,24,34)end)end
 function self.public(s,page)
  if s.empty then self.busy("Sala preparada","Esperando expediente.");return end
  local speech=s.speech or {};local who,col=speaker(speech,s.participants or {})
  local text=speech.text or "";if s.publication and not s.published and not s.verdict then who="TRIBUNAL";col=P.gold;text="Sentencia aprobada. Preparando lectura solemne." end
  local source=s.source and not s.publication and s.source or nil
  local maxLines=10;local lines=wrap(text,source and 43 or 70);local max=math.max(1,math.ceil(#lines/maxLines))
  page=(page-1)%max+1
  if not opts.silent then native(who,C.label(s.phase));print(text);if source then print("\nFUENTE: "..source.title.."\n"..source.url)end end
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
  if not opts.silent then native("ESTRADO "..slot,name);print(label);if v then print(v.reason)end end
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
  if sp and role~="verdict" then pcall(sp.playSound,"minecraft:block.wood.place",2,0.65)end
  sleep(.3);self.last=nil
 end
 return self
end
return U
]=],
}

-- Instalador integrado: solo genera los modulos internos que necesita este terminal.
-- No modifica los expedientes, la configuracion ni las claves existentes.
local root = "/.aicourt3_modules/3.0-beta.3"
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
require("court_client").screen("verdict")
