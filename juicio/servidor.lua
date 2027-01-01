-- AI COURT 3.0 beta.1 | server_court
-- Archivo judicial central: iniciar primero. Mismo ID de sala y clave maestra que el juez.
-- Copia solo este archivo al ordenador correspondiente. Ejecuta server_court desde la shell.
-- Requiere CC:Tweaked; DirectGPU es opcional, excepto para el modo visual por pixeles.
-- No requiere copiar ningun otro archivo Lua. Los modulos se instalan automaticamente.
local bundled = {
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
  court_engine = [=[
-- Authoritative judicial state transitions. No AI or UI is trusted with direct state writes.
local C=require("court_common")
local E={}
local outcomes={absolved=true,convicted=true,undetermined=true}
local publicKinds={question=true,statement=true,silence=true,judge=true,lawyer=true,helper=true,intervention=true,source=true,opening=true,closing=true,final_word=true,correction=true,ruling=true,audit=true,sentence=true,appeal=true}
local function must(x,msg)if not x then error(msg,0)end;return x end
local function slot(t,n) n=tonumber(n);must(n and n%1==0 and t.participants[n],"Estrado inexistente");return n,t.participants[n]end
local function validText(x,max)return must(C.text(x,max),"Texto vacio o demasiado largo")end
function E.event(t,kind,role,n,text,extra)
 local e={id=#t.events+1,time=C.now(),kind=kind,role=role,slot=n or 0,text=text or ""}
 for k,v in pairs(extra or {})do e[k]=v end
 t.events[#t.events+1]=e
 if publicKinds[kind] then t.speech={id=e.id,role=role,slot=n or 0,text=text or "",kind=kind,source=e.sourceId,at=e.time} end
 return e
end
local function team(t,n) return t.private[tostring(n)] end
function E.new(id,a,rules)
 must(type(a)=="table","Juicio invalido")
 local title=validText(a.title,120);local facts=validText(a.facts,C.MAX_FACTS)
 must(type(a.participants)=="table" and #a.participants>=1 and #a.participants<=C.MAX_DEFENDANTS,"Entre 1 y 10 acusados")
 local people,teams,names={},{},{}
 for i,p in ipairs(a.participants)do
  must(type(p)=="table","Participante invalido")
  local name=validText(p.name,40);local norm=C.trim(name):lower();must(not names[norm],"Nombre repetido: "..name);names[norm]=true
  local h=nil;if p.helper and p.helper~="" then h=validText(p.helper,40);local k=C.trim(h):lower();must(not names[k],"Nombre repetido: "..h);names[k]=true end
  must(p.lawyer=="assigned" or p.lawyer=="private","Tipo de abogado invalido")
  people[i]={id=i,name=name,lawyer=p.lawyer,helper=h,joined=false,helperJoined=false,paid=p.lawyer=="private" and p.paid==true or false}
  if p.lawyer=="private" then must(p.paid==true,"Confirma el pago o autorizacion del abogado privado") end
  teams[tostring(i)]={messages={},consults=0}
 end
 local limit=tonumber(a.maxQuestions) or 8
 must(limit%1==0 and limit>=1 and limit<=40,"Maximo de preguntas: 1-40")
 local t={version=3,id=id,title=title,facts=facts,established=type(a.established)=="string" and a.established:sub(1,8000) or "",severe=a.severe==true,
  created=C.now(),revision=1,phase="registration",cursor=1,participants=people,private=teams,rules=C.copy(rules or {}),events={},requests={},sources={},appeals={},questionCount=0,maxQuestions=limit,
  interventions=0,lawyerUses={},pending=nil,decision=nil,publication=nil,warnings={},priorDecisions={}}
 E.event(t,"opening","judge",0,"Se convoca a los participantes. Esperando comparecencia.")
 return t
end
local function isPhase(t,...)for i=1,select("#",...)do if t.phase==select(i,...)then return true end end;return false end
local function active(t)must(not isPhase(t,"final","suspended"),"Audiencia no activa")end
local function noPending(t)must(not t.pending,"Hay una pregunta pendiente")end
local function pendingRequests(t)
 for _,r in ipairs(t.requests)do if r.status=="pending" and r.public then return true end end;return false
end
local function move(t,phase) t.phase=phase;t.cursor=1;t.decision=nil end
local function invalidate(t)
 if t.phase=="review" or t.phase=="deliberation" then t.decision=nil;t.phase="deliberation";t.audit=nil end
end
function E.join(t,role,n,sender)
 local _,p=slot(t,n)
 if role=="defendant" then
  must(not p.computer or p.computer==sender,"Estrado asociado a otro ordenador");p.computer=sender;p.joined=true
 else
  must(p.helper,"Este estrado no tiene ayudante");must(not p.helperComputer or p.helperComputer==sender,"Ayudante asociado a otro ordenador");p.helperComputer=sender;p.helperJoined=true
 end
end
function E.checkRole(t,role,n,sender)
 local _,p=slot(t,n)
 must(role=="defendant" and p.computer==sender or role=="assistant" and p.helper and p.helperComputer==sender,"Terminal no registrado")
 return p
end
function E.player(t,role,n,sender,op,a)
 local p=E.checkRole(t,role,n,sender)
 if op=="answer" then
  active(t);local q=must(t.pending,"No hay pregunta");must(q.slot==n and q.role==role and a.questionId==q.id,"Pregunta no corresponde a este terminal")
  local silence=a.silence==true;local text=silence and "Renuncia a responder (sin inferir culpabilidad)." or validText(a.text)
  local kind=silence and "silence" or (q.stage=="last" and "final_word" or "statement")
  E.event(t,kind,role,n,text,{questionId=q.id,stage=q.stage})
  t.pending=nil
  if q.stage=="initial" or q.stage=="last" then t.cursor=t.cursor+1 end
  if q.stage=="hearing" then t.lastAnswerSlot=n end
 elseif op=="team" then
  active(t);local text=validText(a.text,2000);local messages=team(t,n).messages;must(#messages<200,"Limite de mensajes de equipo alcanzado")
  messages[#messages+1]={time=C.now(),role=role,text=text}
 elseif op=="request" then
  active(t);must(t.phase~="registration","La audiencia aun no ha empezado")
  local kinds={word=true,opinion=true,disagree=true,clarify=true,question=true,evidence=true,source=true,correct=true,error=true,recess=true,mediation=true,recusal=true,lawyer=true}
  must(kinds[a.kind],"Solicitud invalida");local text=validText(a.text,3000)
  local count=0;for _,r in ipairs(t.requests)do if r.slot==n and r.status=="pending" then count=count+1 end end
  must(count<8 and #t.requests<150,"Demasiadas solicitudes")
  t.requests[#t.requests+1]={id=#t.requests+1,slot=n,role=role,kind=a.kind,text=text,status="pending",public=true,time=C.now()}
  invalidate(t)
 elseif op=="consult" then
  active(t);must(p.lawyer=="private","Asesoramiento individual IA reservado a defensa privada")
  local tm=team(t,n);must(tm.consults<5,"Limite de consultas privadas alcanzado")
  for _,r in ipairs(t.requests)do must(not(r.slot==n and r.kind=="consult" and r.status=="pending"),"Consulta pendiente")end
  tm.consults=tm.consults+1
  t.requests[#t.requests+1]={id=#t.requests+1,slot=n,role=role,kind="consult",text=validText(a.text,2000),status="pending",public=false,time=C.now()}
 elseif op=="appeal" then
  must(t.phase=="final","Solo se impugnan sentencias publicadas")
  for _,r in ipairs(t.appeals)do must(not(r.slot==n and r.status=="pending"),"Ya existe impugnacion pendiente")end
  must(#t.appeals<50,"Limite de impugnaciones")
  t.appeals[#t.appeals+1]={id=#t.appeals+1,slot=n,role=role,text=validText(a.text,3000),status="pending",time=C.now()}
 else error("Operacion de jugador invalida",0)end
end
local function ask(t,role,n,text,stage)
 noPending(t);local _,p=slot(t,n)
 must(role=="defendant" or (role=="assistant" and p.helper),"Destinatario invalido")
 local e=E.event(t,"question","judge",0,validText(text,2000),{target=n,targetRole=role,stage=stage})
 t.pending={id=e.id,slot=n,role=role,text=text,stage=stage}
 if stage=="hearing" then t.questionCount=t.questionCount+1 end
end
function E.validateVerdict(t,d)
 must(type(d)=="table" and type(d.verdicts)=="table" and #d.verdicts==#t.participants,"Faltan veredictos individuales")
 must(C.text(d.summary,6000),"Falta discurso de sentencia")
 local checked={};local seen={}
 for _,v in ipairs(d.verdicts)do
  must(type(v)=="table","Veredicto invalido");local n=tonumber(v.slot);must(n and n%1==0 and t.participants[n] and not seen[n],"Acusado omitido, repetido o inexistente");seen[n]=true
  must(outcomes[v.outcome],"Resultado invalido");must(C.text(v.reason,3000),"Faltan fundamentos")
  must(type(v.eventIds)=="table" and type(v.ruleIds)=="table" and #v.eventIds<=100 and #v.ruleIds<=50,"Referencias invalidas o excesivas")
  local evs,rs={},{};local evidence=false
  for _,id in ipairs(v.eventIds)do id=tonumber(id);local e=id and t.events[id];must(e,"Referencia a declaracion inexistente")
   if (e.kind=="statement" or e.kind=="final_word" or e.kind=="correction" or e.kind=="intervention") then evidence=true end;evs[#evs+1]=id
  end
  for _,id in ipairs(v.ruleIds)do id=tonumber(id);local found=false;for _,r in ipairs(t.rules)do if r.id==id then found=true;break end end;must(found,"Norma inexistente");rs[#rs+1]=id end
  if v.outcome=="convicted" then
   must(#rs>0,"No se puede condenar sin norma aplicable")
   must(evidence or C.trim(t.established)~="","No hay declaracion o hecho acreditado que fundamente una condena")
   must(#evs>0 or C.trim(t.established)~="","Condena sin referencia")
  end
  checked[n]={slot=n,outcome=v.outcome,reason=v.reason,eventIds=evs,ruleIds=rs}
 end
 return {summary=d.summary,verdicts=checked,model=tostring(d.model or "sin especificar"):sub(1,120)}
end
function E.admin(t,op,a)
 if op=="start" then
  must(t.phase=="registration","Ya se inicio");if not a.force then for _,p in ipairs(t.participants)do must(p.joined and (not p.helper or p.helperJoined),"Faltan participantes por conectar")end end
  move(t,"opening");E.event(t,"opening","judge",0,"Se abre la audiencia.")
 elseif op=="speech" then
  active(t);noPending(t);must(isPhase(t,"opening","hearing"),"Fase incompatible")
  E.event(t,"judge","judge",0,validText(a.text,6000))
  if t.phase=="opening" then move(t,"initial") end
  if a.sourceId then local src=t.sources[tonumber(a.sourceId) or -1];must(src,"Fuente inexistente");t.speech.source=src.id;t.events[#t.events].sourceId=src.id end
 elseif op=="mandatory" then
  noPending(t);must(isPhase(t,"initial","last"),"No es fase de declaraciones obligatorias")
  if t.cursor>#t.participants then
   if t.phase=="last" then move(t,"deliberation")else move(t,"defense")end
  else
   local text=t.phase=="initial" and "Exponga libremente su version inicial de los hechos, o ejerza su derecho a guardar silencio." or "Tiene derecho a la ultima palabra. Exponga lo que considere necesario, o renuncie a intervenir."
   ask(t,"defendant",t.cursor,text,t.phase)
  end
 elseif op=="waive" then
  active(t);local q=must(t.pending,"No hay pregunta");must(a.confirm==true,"Confirmacion requerida");E.event(t,"silence","judge",0,"No se recibio respuesta; no implica culpabilidad. "..validText(a.reason,800),{questionId=q.id,target=q.slot,stage=q.stage});t.pending=nil;if q.stage=="initial" or q.stage=="last" then t.cursor=t.cursor+1 end
 elseif op=="lawyer" then
  active(t);noPending(t);local n,p=slot(t,a.slot)
  local text=validText(a.text,5000)
  must(isPhase(t,"defense","hearing","closing"),"Fase no admite alegato")
  if t.phase~="hearing" then must(n==t.cursor,"Turno de abogado incorrecto") else
   local key=tostring(n);local uses=t.lawyerUses[key] or 0;must(uses<(p.lawyer=="private" and 6 or 2),"Limite de intervenciones del abogado");t.lawyerUses[key]=uses+1
  end
  E.event(t,"lawyer","lawyer",n,text,{stage=t.phase,model=tostring(a.model or ""):sub(1,120)})
  if t.phase=="defense" or t.phase=="closing" then
   t.cursor=t.cursor+1
   if t.cursor>#t.participants then move(t,t.phase=="defense" and "hearing" or "last") end
  end
 elseif op=="ask" then
  must(t.phase=="hearing","Solo se interroga en fase de audiencia");must(t.questionCount<t.maxQuestions,"Limite de preguntas alcanzado")
  ask(t,a.role or "defendant",a.slot,a.text,"hearing")
 elseif op=="lawyer_question" then
  must(t.phase=="hearing","Fase incorrecta");noPending(t);local n=slot(t,a.slot)
  E.event(t,"question","judge",0,validText(a.text,2000),{target=n,targetRole="lawyer",stage="hearing"})
 elseif op=="resolve" then
  active(t);local r=must(t.requests[tonumber(a.id) or -1],"Solicitud inexistente");must(r.status=="pending" and r.public,"Solicitud no disponible")
  local decision=a.admit==true;local reason=validText(a.reason,3000)
  r.status=decision and "admitted" or "rejected";r.reason=reason
  if decision then E.event(t,r.kind=="correct" and "correction" or "intervention",r.role,r.slot,r.text,{requestId=r.id,requestKind=r.kind})end
  E.event(t,"ruling","judge",0,(decision and "Solicitud admitida. " or "Solicitud rechazada. ")..reason,{requestId=r.id})
  invalidate(t)
 elseif op=="consult_reply" then
  active(t);local r=must(t.requests[tonumber(a.id) or -1],"Consulta inexistente");must(r.kind=="consult" and r.status=="pending","Consulta no pendiente");r.status="answered"
  local m=team(t,r.slot).messages;m[#m+1]={time=r.time,role=r.role,text=r.text};m[#m+1]={time=C.now(),role="lawyer",text=validText(a.text,4000),model=tostring(a.model or ""):sub(1,120)}
 elseif op=="source" then
  active(t);noPending(t);must(#t.sources<35,"Limite de fuentes")
  local s={id=#t.sources+1,title=validText(a.title,240),url=validText(a.url,1500),excerpt=validText(a.excerpt,3000),publisher=validText(a.publisher,120),queried=C.now(),image=type(a.image)=="string" and a.image:sub(1,1500) or nil}
  must(s.url:match("^https://"),"Solo fuentes HTTPS")
  t.sources[#t.sources+1]=s;E.event(t,"source","judge",0,validText(a.speech or ("Fuente consultada: "..s.title),4000),{sourceId=s.id})
 elseif op=="close" then
  must(t.phase=="hearing","Fase incorrecta");noPending(t);must(not pendingRequests(t),"Resuelve primero las solicitudes publicas pendientes");move(t,"closing")
 elseif op=="propose" then
  must(t.phase=="deliberation" or t.phase=="review","Fase incorrecta");noPending(t);must(not pendingRequests(t),"Hay solicitudes pendientes")
  t.decision=E.validateVerdict(t,a.decision);t.audit=nil;t.phase="review";E.event(t,"audit","judge",0,"Borrador de sentencia elaborado. Verificacion independiente pendiente.")
 elseif op=="audit" then
  must(t.phase=="review" and t.decision,"No hay sentencia que auditar")
  must(type(a.pass)=="boolean" and C.text(a.reason,5000) and C.text(a.model,120),"Auditoria invalida")
  must(a.model~=t.decision.model,"El auditor debe usar un modelo distinto")
  t.audit={pass=a.pass,reason=a.reason,model=a.model,time=C.now()}
  E.event(t,"audit","judge",0,(a.pass and "Auditoria sin inconsistencias detectadas. " or "Auditoria detecta problemas. ")..a.reason)
 elseif op=="publish" then
  must(t.phase=="review" and t.decision and t.audit and t.audit.pass,"Se requiere auditoria independiente favorable")
  must(a.confirm==true,"Confirmacion administrativa obligatoria");noPending(t);must(not pendingRequests(t),"Solicitudes pendientes")
  t.decision=E.validateVerdict(t,t.decision);t.phase="final";t.finished=C.now()
  t.publication={time=C.now()+4500,verdicts=C.copy(t.decision.verdicts),summary=t.decision.summary}
  E.event(t,"sentence","judge",0,t.decision.summary)
 elseif op=="reopen" then
  must(t.phase=="review" or t.phase=="deliberation","Solo antes de publicar");move(t,"hearing");t.audit=nil
 elseif op=="suspend" then
  active(t);t.resumePhase=t.phase;t.phase="suspended";E.event(t,"judge","judge",0,"Audiencia suspendida: "..validText(a.reason,2000))
 elseif op=="resume" then
  must(t.phase=="suspended" and t.resumePhase,"Audiencia no suspendida");t.phase=t.resumePhase;t.resumePhase=nil
 elseif op=="warn" then
  active(t);local n=slot(t,a.slot);t.warnings[tostring(n)]=(t.warnings[tostring(n)] or 0)+1
  E.event(t,"ruling","judge",0,"Advertencia de conducta (no afecta la culpabilidad original): "..validText(a.reason,2000),{target=n})
 elseif op=="appeal_review" then
  must(t.phase=="final","Sentencia no publicada");local r=must(t.appeals[tonumber(a.id) or -1],"Impugnacion inexistente");must(r.status=="pending","Impugnacion resuelta")
  r.status="reviewed";r.review=validText(a.text,5000);r.model=tostring(a.model or ""):sub(1,120)
  -- A review cannot silently change the original sentence.
 elseif op=="retry_opening" then error("Operacion no disponible",0)
 else error("Operacion judicial desconocida: "..tostring(op),0) end
end
function E.summary(t) return {id=t.id,title=t.title,phase=t.phase,created=t.created,revision=t.revision,count=#t.participants}end
function E.snapshot(t,role,n)
 if not t then return {empty=true,now=C.now()}end
 local p={}
 for i,x in ipairs(t.participants)do p[i]={id=i,name=x.name,joined=x.joined,helper=x.helper,helperJoined=x.helperJoined} end
 local s={id=t.id,title=t.title,phase=t.phase,revision=t.revision,participants=p,speech=t.speech,cursor=t.cursor,questions=t.questionCount,maxQuestions=t.maxQuestions,publication=t.publication and {time=t.publication.time},now=C.now()}
 if t.speech and t.speech.source then s.source=t.sources[t.speech.source]end
 if role=="admin" then
  s.participants=C.copy(t.participants);s.pending=t.pending;s.decision=t.decision;s.audit=t.audit;s.appeals={};for _,a in ipairs(t.appeals)do s.appeals[#s.appeals+1]={id=a.id,slot=a.slot,status=a.status,text=a.text:sub(1,160)}end;s.requestCount=0;s.eventCount=#t.events;s.sourceCount=#t.sources
  s.requests={};for _,r in ipairs(t.requests)do if r.status=="pending" then s.requests[#s.requests+1]={id=r.id,slot=r.slot,kind=r.kind,role=r.role,text=r.text:sub(1,160),public=r.public};s.requestCount=s.requestCount+1 end end
 elseif role=="defendant" or role=="assistant" then
  local x=t.participants[n];s.self=x and {name=role=="assistant" and x.helper or x.name,lawyer=x.lawyer,helper=x.helper};s.pending=t.pending and t.pending.slot==n and t.pending.role==role and t.pending or nil
  s.appeals={};for _,a in ipairs(t.appeals)do if a.slot==n and #s.appeals<4 then s.appeals[#s.appeals+1]=a end end
  s.eventCount=#t.events;s.requests={};for _,r in ipairs(t.requests)do if r.slot==n and #s.requests<12 and r.status=="pending" then s.requests[#s.requests+1]={id=r.id,kind=r.kind,text=r.text:sub(1,200),status=r.status}end end
  local messages=team(t,n).messages; s.team={};for i=math.max(1,#messages-5),#messages do local m=messages[i];s.team[#s.team+1]={role=m.role,text=m.text:sub(1,1500),time=m.time}end
 end
 if t.publication and C.now()<t.publication.time and role~="admin" then s.speech={id=t.speech.id,kind="ceremony",role="judge",text="Preparando la lectura de sentencia.",slot=0};s.source=nil end
 if t.publication and C.now()>=t.publication.time then
  if role=="verdict" or role=="defendant" or role=="assistant" then s.verdict=t.publication.verdicts[n]
  else s.published=true end
 end
 return s
end
return E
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
  court_store = [=[
local C=require("court_common")
local E=require("court_engine")
local S={}
function S.open(room)
 local root="db_court_"..room;local dir=root.."/trials";fs.makeDir(dir)
 local self={root=root,dir=dir,index={},nextId=1,active=nil}
 local function trialPath(id)return dir.."/"..C.id(id)..".json" end
 local seen={}
 for _,f in ipairs(fs.list(dir))do
  local id=tonumber(f:match("^(%d+)%.json$") or f:match("^(%d+)%.json%.bak$") or f:match("^(%d+)%.json%.tmp$"))
  if id and not seen[id]then
   seen[id]=true;self.nextId=math.max(self.nextId,id+1)
   local t=C.recover(trialPath(id))
   if t and t.id==id and t.version==3 then self.index[id]=E.summary(t) else print("AVISO: expediente dañado #"..id.."; conservado.")end
  end
 end
 local state=C.recover(root.."/aicourt3_state.json")or {revision=0}
 self.nextId=math.max(self.nextId,state.nextId or 1)
 self.active=(state.active and self.index[state.active]) and state.active or nil
 if not self.active then for id in pairs(self.index)do if not self.active or id>self.active then self.active=id end end end
 local rulesPath=root.."/rules3.json"
 local r=C.recover(rulesPath)
 if not r then
  r={revision=1,nextId=1,rules={}}
  local old=C.read(root.."/rules.json")
  if old and type(old.rules)=="table" then
   for _,v in pairs(old.rules)do if type(v)=="table" and tonumber(v.id) and C.text(v.text,4000) then
    r.rules[#r.rules+1]={id=tonumber(v.id),text=v.text};r.nextId=math.max(r.nextId,tonumber(v.id)+1)
   end end
   table.sort(r.rules,function(a,b)return a.id<b.id end)
  end
  C.write(rulesPath,r)
 end
 self.rules=r
 function self.load(id)
  id=tonumber(id or self.active);if not id or not self.index[id]then return nil end
  return C.recover(trialPath(id))
 end
 local function saveState()
  state={active=self.active,nextId=self.nextId,revision=(state.revision or 0)+1};C.write(root.."/aicourt3_state.json",state)
 end
 function self.save(t)
  C.write(trialPath(t.id),t);self.index[t.id]=E.summary(t)
 end
 function self.create(a)
  local current=self.load()
  if current and current.phase~="final" and current.phase~="suspended" then error("Finaliza o suspende la audiencia actual",0)end
  local id=self.nextId
  local t=E.new(id,a,self.rules.rules)
  self.save(t);self.active=id;self.nextId=id+1;saveState();return t
 end
 function self.select(id)
  local t=self.load(id);if not t then error("Expediente no encontrado",0)end
  local current=self.load()
  if current and current.id~=t.id and current.phase~="final" and current.phase~="suspended" then error("Suspende antes la audiencia activa",0)end
  self.active=t.id;saveState();return t
 end
 function self.list(query,offset)
  query=tostring(query or ""):lower();offset=math.max(0,math.floor(tonumber(offset)or 0));local out={}
  for _,x in pairs(self.index)do if (C.id(x.id).." "..x.title):lower():find(query,1,true) then out[#out+1]=x end end
  table.sort(out,function(a,b)return a.id>b.id end);local page={};for i=offset+1,math.min(#out,offset+20)do page[#page+1]=out[i]end
  return {items=page,total=#out}
 end
 function self.addRule(text)
  assert(C.text(text,4000),"Norma invalida");local copy=C.copy(self.rules);assert(#copy.rules<200,"Limite de normas")
  local id=copy.nextId;copy.nextId=id+1;copy.rules[#copy.rules+1]={id=id,text=text};copy.revision=copy.revision+1;C.write(rulesPath,copy);self.rules=copy;return id
 end
 function self.deleteRule(id)
  local copy=C.copy(self.rules)
  for i,r in ipairs(copy.rules)do if r.id==tonumber(id) then table.remove(copy.rules,i);copy.revision=copy.revision+1;C.write(rulesPath,copy);self.rules=copy;return true end end
  error("Norma no encontrada",0)
 end
 return self
end
return S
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
local C=require("court_common")
local N=require("court_net")
local S=require("court_store")
local E=require("court_engine")
local c=C.config("server")
C.openNet();local proto=C.protocol(c.room)
local db=S.open(c.room)
rednet.host(proto,"court3_server")
local active=db.load();local replay=nil
print("AI COURT "..C.VERSION.." | Archivo central | Sala "..c.room)
print("Datos: "..db.root.."/trials")
local function get(id)
 if not id or id==db.active then return active end
 return db.load(id)
end
local function must(x,m)if not x then error(m,0)end;return x end
local function commit(t,fn)
 local clone=C.copy(t);fn(clone);clone.revision=(t.revision or 0)+1
 db.save(clone);if clone.id==db.active then active=clone;replay=nil end;return clone
end
local function page(arr,offset,size)
 offset=math.max(0,math.floor(tonumber(offset)or 0));local res={}
 for i=offset+1,math.min(#arr,offset+size)do res[#res+1]=arr[i]end
 return {items=res,total=#arr}
end
local function admin(op,a)
 if op=="list" then return db.list(a.query,a.offset) end
 if op=="rules" then return page(db.rules.rules,a.offset,8)end
 if op=="add_rule" then return {id=db.addRule(a.text)} end
 if op=="delete_rule" then return {ok=db.deleteRule(a.id)} end
 if op=="create" then active=db.create(a);replay=nil;return E.snapshot(active,"admin")end
 if op=="select" then active=db.select(a.id);replay=nil;return E.snapshot(active,"admin")end
 if op=="state" then return E.snapshot(active,"admin")end
 if op=="connections" then
  local out={projector=N.key(c.secret,c.room,"projector"),verdicts={},participants={}}
  for i=1,C.MAX_DEFENDANTS do out.verdicts[i]=N.key(c.secret,c.room,"verdict:"..i)end
  if active then for i,p in ipairs(active.participants)do
   out.participants[i]={name=p.name,defendant=N.key(c.secret,c.room,"defendant:"..active.id..":"..i),assistant=p.helper and N.key(c.secret,c.room,"assistant:"..active.id..":"..i) or nil}
  end end;return out
 end
 local t=must(get(a.trial),"No hay expediente")
 if op=="context" then
  -- Payment selection and private channels excluded from the judge/auditor evidence.
  local p={};for i,x in ipairs(t.participants)do p[i]={slot=i,name=x.name,helper=x.helper}end
  return {id=t.id,title=t.title,facts=t.facts,established=t.established,phase=t.phase,participants=p,questionCount=t.questionCount,maxQuestions=t.maxQuestions,revision=t.revision,severe=t.severe,rulesCount=#t.rules,sourcesCount=#t.sources,eventCount=#t.events}
 elseif op=="events" then return page(t.events,a.offset,4)
 elseif op=="trial_rules" then return page(t.rules,a.offset,5)
 elseif op=="sources" then return page(t.sources,a.offset,3)
 elseif op=="request" then return must(t.requests[tonumber(a.id)or -1],"Solicitud inexistente")
 elseif op=="appeal_get" then return must(t.appeals[tonumber(a.id)or -1],"Impugnacion inexistente")
 elseif op=="team_messages" then
  local n=tonumber(a.slot);must(t.participants[n],"Estrado inexistente");return page(t.private[tostring(n)].messages,a.offset,5)
 elseif op=="team_context" then
  local i=tonumber(a.slot);local p=must(t.participants[i],"Estrado inexistente")
  return {lawyer=p.lawyer,consults=t.private[tostring(i)].consults,messages=page(t.private[tostring(i)].messages,a.offset,5)}
 elseif op=="replay" then
  must(t.phase=="final","Solo se reproducen sentencias archivadas");local e=must(t.events[tonumber(a.eventId)or -1],"Evento inexistente")
  must(t.id==db.active,"Selecciona el expediente archivado primero")
  replay={id=e.id,role=e.role,slot=e.slot,text=e.text,kind=e.kind,source=e.sourceId,at=C.now()};return {ok=true}
 elseif op=="stop_replay" then replay=nil;return {ok=true}
 elseif op=="unbind" then
  must(t.id==db.active and t.phase~="final","No es audiencia activa")
  local n=tonumber(a.slot);return E.snapshot(commit(t,function(x)local p=must(x.participants[n],"Estrado invalido");if a.role=="assistant" then p.helperComputer=nil;p.helperJoined=false else p.computer=nil;p.joined=false end end),"admin")
 elseif op=="appeal_review" then
  if a.expectedRevision then must(t.revision==a.expectedRevision,"El expediente ha cambiado; recarga")end
  local clone=commit(t,function(x)E.admin(x,op,a)end);return E.summary(clone)
 else
  must(t.id==db.active,"Selecciona el expediente primero")
  if a.expectedRevision then must(t.revision==a.expectedRevision,"El expediente ha cambiado; recarga antes de continuar")end
  if op=="propose" or op=="audit" or op=="publish" then must(a.expectedRevision~=nil,"Falta revision de expediente")end
  local clone=commit(t,function(x)E.admin(x,op,a)end);return E.snapshot(clone,"admin")
 end
end
local function routeInfo(r)
 if r=="admin" or r=="projector" then return r end
 local n=tonumber(r:match("^verdict:(%d+)$"));if n and n>=1 and n<=10 then return "verdict",nil,n end
 local role,id,slot=r:match("^(%a+):(%d+):(%d+)$")
 slot=tonumber(slot);id=tonumber(id)
 if (role=="defendant" or role=="assistant") and id and slot and slot>=1 and slot<=10 then return role,id,slot end
end
local function dispatch(role,id,n,sender,op,a)
 if role=="admin" then return admin(op,a)end
 if role=="projector" or role=="verdict" then
  must(op=="state","Pantalla de solo lectura")
  local s=E.snapshot(active,role,n)
  if role=="projector" and replay then s.speech=replay;s.replay=true;s.source=replay.source and active.sources[replay.source] or nil end
  return s
 end
 local t=must(get(id),"No existe ese juicio")
 if op=="join" then
  must(t.phase~="final" or t.participants[n] and (role=="defendant" and t.participants[n].computer==sender or role=="assistant" and t.participants[n].helperComputer==sender),"Juicio finalizado")
  local p=t.participants[n];if p and (role=="defendant" and p.computer==sender and p.joined or role=="assistant" and p.helperComputer==sender and p.helperJoined) then return E.snapshot(t,role,n) end
  local clone=commit(t,function(x)E.join(x,role,n,sender)end);return E.snapshot(clone,role,n)
 end
 E.checkRole(t,role,n,sender)
 if op=="state" then return E.snapshot(t,role,n)
 elseif op=="events" then local events=t.events;if t.publication and C.now()<t.publication.time then events=C.copy(events);events[#events]=nil end;return page(events,a.offset,4)
 elseif op=="rules" then return page(t.rules,a.offset,5)
 elseif op=="sources" then return page(t.sources,a.offset,3)
 elseif op=="team_messages" then return page(t.private[tostring(n)].messages,a.offset,5)
 else
  must(t.id==db.active or op=="appeal","Juicio no seleccionado")
  local clone=commit(t,function(x)E.player(x,role,n,sender,op,a)end);return E.snapshot(clone,role,n)
 end
end
while true do
 local sender,p=rednet.receive(proto)
 if type(p)=="table" and type(p.route)=="string" and #p.route<=64 and p.room==c.room then
  local role,id,n=routeInfo(p.route)
  if role then
   local key=N.key(c.secret,c.room,p.route)
   local body=N.open(p,c.room,key,sender)
   if body and type(body.request)=="string" and #body.request<=140 and type(body.op)=="string" and type(body.args)=="table" then
    local ok,result=pcall(function()
     if body.op=="discover" then return {service="court3_server"} end
     if body.op=="state" then
      local t=(role=="defendant" or role=="assistant") and get(id) or active
      if role=="defendant" or role=="assistant" then must(t,"No existe ese juicio");E.checkRole(t,role,n,sender)end
      local token=t and (t.id..":"..t.revision..":"..tostring(t.publication and C.now()>=t.publication.time or false)..":"..tostring(role=="projector" and replay and replay.id or "")) or "empty"
      if body.args.stateToken==token then return {unchanged=true}end
      local value=dispatch(role,id,n,sender,body.op,body.args);value.stateToken=token;return value
     end
     return dispatch(role,id,n,sender,body.op,body.args)
    end)
    local answer={request=body.request,ok=ok}
    if ok then answer.value=result else answer.error=tostring(result):sub(1,800) end
    local sent,err=pcall(function()rednet.send(sender,N.seal(c.room,p.route,key,sender,answer),proto)end)
    if not sent then print("Error de transporte: "..tostring(err))end
    if ok and (body.op=="create" or body.op=="publish" or body.op=="join" or body.op=="answer" or body.op=="suspend" or body.op=="resume") then print(role.." "..body.op.." / juicio "..tostring(db.active))end
   end
  end
 end
end
