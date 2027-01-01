-- AI COURT 3.0 beta.3 | server_court
-- Archivo judicial central: iniciar primero. Descubrimiento automatico de terminales.
-- Copia solo este archivo al ordenador correspondiente. Ejecuta server_court desde la shell.
-- Requiere CC:Tweaked; DirectGPU es opcional, excepto para el modo visual por pixeles.
-- No requiere copiar ningun otro archivo Lua. Los modulos se instalan automaticamente.
local bundled = {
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
  court_pairing = [=[
local C=require("court_common")
local P={}
function P.resolve(t,role,sender,name)
 if not t then return nil,"Esperando un juicio" end
 local wanted=C.trim(name):lower()
 if wanted=="" then return nil,"Introduce tu nombre de jugador" end
 local field=role=="assistant" and "helperComputer" or "computer"
 local nameField=role=="assistant" and "helper" or "name"
 for i,p in ipairs(t.participants)do
  if p[field]==sender then
   if C.trim(p[nameField]):lower()==wanted then return i end
   return nil,"Este ordenador ya pertenece a otro participante; consulta al juez."
  end
 end
 for i,p in ipairs(t.participants)do
  if C.trim(p[nameField]):lower()==wanted then
   if p[field] and p[field]~=sender then return nil,"Nombre vinculado a otro ordenador; consulta al juez." end
   if t.phase=="final" then return nil,"Juicio archivado; esperando nueva audiencia" end
   return i
  end
 end
 return nil,"Tu nombre no figura en el juicio seleccionado."
end
function P.open(root)
 local path=root.."/terminals.json"
 local data=C.recover(path) or {verdicts={},revision=0}
 data.verdicts=data.verdicts or {}
 local function save()data.revision=(data.revision or 0)+1;C.write(path,data)end
 local obj={}
 function obj.judge(id)
  if data.judge and data.judge~=id then return false end
  if not data.judge then data.judge=id;save()end
  return true
 end
 function obj.verdict(id,hint)
  local key=tostring(id);if data.verdicts[key] then return data.verdicts[key]end
  local used={};for _,n in pairs(data.verdicts)do used[n]=true end
  local n=tonumber(hint)
  if not n or n%1~=0 or n<1 or n>C.MAX_DEFENDANTS or used[n] then
   n=nil;for i=1,C.MAX_DEFENDANTS do if not used[i] then n=i;break end end
  end
  if n then data.verdicts[key]=n;save()end
  return n
 end
 function obj.status()return C.copy(data)end
 function obj.unbind(n)
  for id,slot in pairs(data.verdicts)do if slot==n then data.verdicts[id]=nil;save();return true end end
  return false
 end
 return obj
end
return P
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
local C=require("court_common")
local N=require("court_net")
local S=require("court_store")
local E=require("court_engine")
local P=require("court_pairing")
local c=C.config("server")
C.openNet();local proto=C.protocol(c.room)
local db=S.open(c.room)
local pairing=P.open(db.root)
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
 if op=="unbind" and a.role=="verdict" then return {ok=pairing.unbind(tonumber(a.slot))}end
 if op=="connections" then
  local out=pairing.status();out.participants=active and C.copy(active.participants) or {};return out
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
local function dispatch(route,sender,op,a)
 if route=="admin" then must(pairing.judge(sender),"Ya hay otro juez vinculado a esta sala");return admin(op,a)end
 if route=="projector" then
  must(op=="state","Pantalla de solo lectura")
  local s=E.snapshot(active,"projector")
  if replay then s.speech=replay;s.replay=true;s.source=replay.source and active.sources[replay.source] or nil end
  return s
 end
 local role=route:match("^terminal:(%a+)$")
 if role=="verdict" then
  must(op=="state","Pantalla de solo lectura")
  local n=pairing.verdict(sender,a._slot)
  if not n then return {waiting=true,message="Todos los monitores estan asignados"}end
  local s=E.snapshot(active,role,n);s._slot=n;return s
 end
 must(role=="defendant" or role=="assistant","Terminal desconocido")
 local t=active;local n,reason=P.resolve(t,role,sender,a._name)
 if not n then
  if op=="state" or op=="join" then return {waiting=true,message=reason}end
  error(reason,0)
 end
 if op=="state" or op=="join" then
  local p=t.participants[n]
  local already=role=="defendant" and p.computer==sender and p.joined or role=="assistant" and p.helperComputer==sender and p.helperJoined
  if not already then t=commit(t,function(x)E.join(x,role,n,sender)end);print(role.." #"..n.." conectado: "..sender)end
  local s=E.snapshot(t,role,n);s._slot=n;return s
 end
 must(a._trial==t.id,"La audiencia ha cambiado. Espera la reconexion automatica.")
 E.checkRole(t,role,n,sender)
 if op=="events" then local events=t.events;if t.publication and C.now()<t.publication.time then events=C.copy(events);events[#events]=nil end;return page(events,a.offset,4)
 elseif op=="rules" then return page(t.rules,a.offset,5)
 elseif op=="sources" then return page(t.sources,a.offset,3)
 elseif op=="team_messages" then return page(t.private[tostring(n)].messages,a.offset,5)
 else
  local clone=commit(t,function(x)E.player(x,role,n,sender,op,a)end);return E.snapshot(clone,role,n)
 end
end
while true do
 local sender,p,protocol=rednet.receive()
 if protocol==N.DISCOVERY and type(p)=="table" and p.v==4 and p.discovery and (not p.room or p.room==c.room) and type(p.challenge)=="string" and #p.challenge<=140 then
  rednet.send(sender,{v=4,discoveryReply=true,room=c.room,challenge=p.challenge,service="court3_server"},N.DISCOVERY)
 elseif protocol==proto and type(p)=="table" and type(p.route)=="string" and #p.route<=64 and p.room==c.room then
  local body=N.open(p,c.room,sender)
  if body and type(body.request)=="string" and #body.request<=140 and type(body.op)=="string" and type(body.args)=="table" then
   local ok,result=pcall(function()
    local value=dispatch(p.route,sender,body.op,body.args)
    if body.op=="state" and not value.waiting then
     local token=table.concat({tostring(value.id),tostring(value.revision),tostring(value._slot),tostring(value.published),tostring(value.verdict~=nil),tostring(value.replay),tostring(value.speech and value.speech.id)},":")
     if body.args.stateToken==token then return {unchanged=true}end
     value.stateToken=token
    end
    return value
   end)
   local answer={request=body.request,ok=ok}
   if ok then answer.value=result else answer.error=tostring(result):sub(1,800) end
   local sent,err=pcall(function()rednet.send(sender,N.seal(c.room,p.route,sender,answer),proto)end)
   if not sent then print("Error de transporte: "..tostring(err))end
  end
 end
end
