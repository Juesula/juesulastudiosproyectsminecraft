-- ============================================================
-- WORLDOS 2.4 — WORLDBANK EDITION (COBALT COMPATIBILITY FIX)
-- ============================================================
-- Copyright (c) WorldCorp Industries
-- Arquitectura: Multitarea Real (Parallel API)
-- Motor: Quantum UI Engine v2.0
-- Características Nuevas:
--    1. Sistema de Logs Completo
--    2. Persistencia de Tema
--    3. WorldAS Mejorado (20+ comandos)
--    4. Motor de Sonido Avanzado (12 efectos)
--    5. UI Renovada con Animaciones
--    6. Sistema de Notificaciones Toast Mejorado
-- ============================================================

local WORLDOS_VERSION = "2.4"
local modem_side = "back"
local modem_present = false

local NOTIF_CFG = "/world_data/notifications.cfg"
local notifications_enabled = true
local notification_history = {}
local WORLDOS_UPDATE_PASTEBIN = "ggV3CFWE"
local WORLDOS_UPDATE_TARGET = "startup/os"

print("WorldOS " .. WORLDOS_VERSION .. " - Inicializando hardware...")
if peripheral.getType(modem_side) == "modem" then
    rednet.open(modem_side)
    modem_present = true
    print("[OK] Modem detectado en parte trasera")
else
    print("[WARN] Modem no detectado, buscando alternativas...")
    local m = peripheral.find("modem")
    if m then
        local found_side = peripheral.getName(m)
        if found_side then
            rednet.open(found_side)
            modem_side = found_side
            modem_present = true
            print("[OK] Modem alternativo encontrado en " .. found_side)
        end
    else
        print("[ERROR] Sin conexión de red disponible")
    end
end
sleep(0.3)

-- ============================================================
-- 2. SISTEMA DE LOGS
-- ============================================================
if not fs.exists("/world_data") then fs.makeDir("/world_data") end
if not fs.exists("/world_data/logs") then fs.makeDir("/world_data/logs") end

local function write_log(message, level)
    level = level or "INFO"
    local timestamp = textutils.formatTime(os.time(), true)
    local date = os.day()
    local log_entry = "[" .. date .. " " .. timestamp .. "] [" .. level .. "] " .. message

    local log_file = fs.open("/world_data/logs/system.log", "a")
    log_file.writeLine(log_entry)
    log_file.close()
end

local function load_notifications_cfg()
    if not fs.exists(NOTIF_CFG) then return end
    local h = fs.open(NOTIF_CFG, "r")
    local v = h.readAll() or "1"
    h.close()
    notifications_enabled = (v ~= "0")
end

local function save_notifications_cfg()
    local h = fs.open(NOTIF_CFG, "w")
    h.write(notifications_enabled and "1" or "0")
    h.close()
end

local THEME, toast_notification
local function push_notification(msg, color, duration)
    if not msg or msg == "" then return end
    table.insert(notification_history, {
        time = textutils.formatTime(os.time("local"), true),
        msg = msg,
        color = color or THEME.info
    })
    if #notification_history > 25 then
        table.remove(notification_history, 1)
    end
    if notifications_enabled then
        toast_notification(msg, color, duration)
    end
end


-- ============================================================
-- 3. SISTEMA DE TEMAS Y COLORES MEJORADO
-- ============================================================
THEME = {
    bg = colors.lightGray,
    fg = colors.black,
    accent = colors.blue,
    accent_text = colors.white,
    input = colors.white,
    error = colors.red,
    success = colors.green,
    warning = colors.orange,
    info = colors.lightBlue,
    chrome = colors.lightBlue,
    chrome_text = colors.black,
    card = colors.white,
    card_border = colors.gray,
    muted = colors.gray,
    shadow = colors.gray
}

function SET_THEME(t)
    if t == "oscuro" then
        THEME.bg = colors.black
        THEME.fg = colors.white
        THEME.accent = colors.blue
        THEME.accent_text = colors.white
        THEME.input = colors.lightGray
        THEME.chrome = colors.gray
        THEME.chrome_text = colors.white
        THEME.card = colors.gray
        THEME.card_border = colors.lightGray
        THEME.muted = colors.lightGray
        THEME.shadow = colors.black
    elseif t == "claro" then
        THEME.bg = colors.lightGray
        THEME.fg = colors.black
        THEME.accent = colors.blue
        THEME.accent_text = colors.black
        THEME.input = colors.white
        THEME.chrome = colors.lightBlue
        THEME.chrome_text = colors.black
        THEME.card = colors.white
        THEME.card_border = colors.gray
        THEME.muted = colors.gray
        THEME.shadow = colors.gray
    elseif t == "matrix" then
        THEME.bg = colors.black
        THEME.fg = colors.lime
        THEME.accent = colors.green
        THEME.accent_text = colors.black
        THEME.input = colors.gray
        THEME.chrome = colors.gray
        THEME.chrome_text = colors.white
        THEME.card = colors.black
        THEME.card_border = colors.gray
        THEME.muted = colors.green
        THEME.shadow = colors.gray
    elseif t == "ocean" then
        THEME.bg = colors.blue
        THEME.fg = colors.white
        THEME.accent = colors.cyan
        THEME.accent_text = colors.black
        THEME.input = colors.lightBlue
        THEME.chrome = colors.lightBlue
        THEME.chrome_text = colors.black
        THEME.card = colors.blue
        THEME.card_border = colors.cyan
        THEME.muted = colors.lightGray
        THEME.shadow = colors.lightBlue
    end
    
    -- Guardar preferencia
    local h = fs.open("/world_data/theme.cfg", "w")
    h.write(t)
    h.close()
    write_log("Tema cambiado a: " .. t, "INFO")
end

-- Cargar tema guardado
local function load_theme()
    if fs.exists("/world_data/theme.cfg") then
        local h = fs.open("/world_data/theme.cfg", "r")
        local theme_name = h.readAll()
        h.close()
        if theme_name ~= "" then
            SET_THEME(theme_name)
        end
    end
end

-- ============================================================
-- 4. HERRAMIENTAS GRÁFICAS (UI ENGINE v2.0)
-- ============================================================

local function truncate(text, width)
    if not text then return "" end
    if #text <= width then return text end
    if width <= 3 then return string.sub(text, 1, width) end
    return string.sub(text, 1, width - 3) .. "..."
end

local function truncate_plain(text, width)
    if not text then return "" end
    if width <= 0 then return "" end
    if #text <= width then return text end
    return string.sub(text, 1, width)
end

-- Limpiar pantalla con colores del tema
local function cls(bg, fg)
    bg = bg or THEME.bg
    fg = fg or THEME.fg
    term.setBackgroundColor(bg)
    term.setTextColor(fg)
    term.clear()
    term.setCursorPos(1, 2)
end

-- Dibujar un rectángulo de color
local function draw_rect(x, y, w, h, color)
    local current_bg = term.getBackgroundColor()
    term.setBackgroundColor(color)
    for i = 0, h-1 do
        term.setCursorPos(x, y + i)
        term.write(string.rep(" ", w))
    end
    term.setBackgroundColor(current_bg)
end

-- Escribir texto centrado
local function draw_centered_text(y, text, bg, fg)
    local w, h = term.getSize()
    local x = math.floor((w - #text) / 2) + 1
    term.setCursorPos(x, y)
    if bg then term.setBackgroundColor(bg) end
    if fg then term.setTextColor(fg) end
    term.write(text)
end

local function draw_ios_card(x, y, w, h)
    local gpu = get_gpu_limits()
    if gpu.effects then
        draw_rect(x + 1, y + h, w, 1, THEME.shadow)
        draw_rect(x + w, y + 1, 1, h, THEME.shadow)
    end
    draw_rect(x, y, w, h, THEME.card_border)
    draw_rect(x + 1, y + 1, w - 2, h - 2, THEME.card)
end

local function draw_status_bar()
    local w, _ = term.getSize()
    term.setCursorPos(1, 1)
    term.setBackgroundColor(THEME.chrome)
    term.setTextColor(THEME.chrome_text)
    term.clearLine()

    term.setCursorPos(2, 1)
    term.write("[WIN]")
    local label = os.getComputerLabel() or "WorldOS"
    local time_str = textutils.formatTime(os.time("local"), true)
    local right = "WiFi " .. (modem_present and "On" or "Off") .. "  " .. time_str
    term.setCursorPos(math.max(1, w - #right - 1), 1)
    term.write(right)
    term.setCursorPos(math.floor((w - #label) / 2), 1)
    term.write(label)
    term.setBackgroundColor(THEME.bg)
end

-- Dibujar encabezado profesional mejorado
local function header(title)
    local w, _ = term.getSize()
    draw_status_bar()

    term.setCursorPos(1, 2)
    term.setBackgroundColor(THEME.card)
    term.setTextColor(THEME.fg)
    term.clearLine()
    term.setCursorPos(2, 2)
    term.write(string.upper(title))
    term.setCursorPos(w - 4, 2)
    term.write("[X]")

    term.setCursorPos(1, 3)
    term.setBackgroundColor(THEME.bg)
    term.setTextColor(THEME.card_border)
    term.write(string.rep("─", w))

    term.setBackgroundColor(THEME.bg)
    term.setTextColor(THEME.fg)
    term.setCursorPos(1, 4)
end

-- Pausa del sistema mejorada
local function read_with_home(prompt)
    if prompt then
        term.write(prompt)
    end
    local buffer = ""
    while true do
        local ev = {os.pullEvent()}
        if ev[1] == "char" then
            if ev[2] == "º" then
                error("GO_HOME")
            end
            buffer = buffer .. ev[2]
            term.write(ev[2])
        elseif ev[1] == "key" then
            if ev[2] == keys.enter then
                print("")
                return buffer
            elseif ev[2] == keys.backspace then
                if #buffer > 0 then
                    buffer = buffer:sub(1, -2)
                    local x, y = term.getCursorPos()
                    term.setCursorPos(math.max(1, x - 1), y)
                    term.write(" ")
                    term.setCursorPos(math.max(1, x - 1), y)
                end
            elseif ev[2] == keys.f10 then
                error("GO_HOME")
            end
        end
    end
end

local function wait(msg)
    local w, h = term.getSize()
    term.setCursorPos(1, h - 1)
    term.setBackgroundColor(THEME.bg)
    term.setTextColor(colors.lightGray)
    print("\n" .. (msg or "Presiona ENTER para continuar..."))
    term.setTextColor(THEME.fg)
    read_with_home()
end

-- SISTEMA DE NOTIFICACIONES TOAST MEJORADO
local toast_active = false
toast_notification = function(msg, color, duration)
    if toast_active then return end
    toast_active = true
    
    local x, y = term.getCursorPos()
    local oldBg = term.getBackgroundColor()
    local oldFg = term.getTextColor()
    
    local w, _ = term.getSize()
    local card_w = math.min(w - 4, #msg + 6)
    local card_x = math.floor((w - card_w) / 2)
    draw_rect(card_x, 1, card_w, 3, THEME.card_border)
    draw_rect(card_x + 1, 2, card_w - 2, 1, color or THEME.success)
    term.setCursorPos(card_x + 2, 2)
    term.setTextColor(THEME.accent_text)
    term.setBackgroundColor(color or THEME.success)
    term.write(msg)
    local timer = os.startTimer(duration or 3)
    while true do
        local ev = {os.pullEvent()}
        if ev[1] == "timer" and ev[2] == timer then
            break
        end
    end

    draw_rect(card_x, 1, card_w, 3, THEME.bg)
    term.setBackgroundColor(oldBg)
    term.setTextColor(oldFg)
    term.setCursorPos(x, y)

    toast_active = false
end

-- Barra de progreso animada


-- ============================================================
-- 5. MOTOR DE SONIDO AVANZADO
-- ============================================================
local speaker = peripheral.find and peripheral.find("speaker") or nil

local function play_sound(sound_type)
    if not speaker then return end
    
    if sound_type == "click" then
        speaker.playNote("bit", 1, 14)
    elseif sound_type == "success" then
        speaker.playNote("harp", 1, 12)
        sleep(0.08)
        speaker.playNote("harp", 1, 16)
    elseif sound_type == "error" then
        speaker.playNote("bass", 1, 6)
        sleep(0.1)
        speaker.playNote("bass", 1, 4)
    elseif sound_type == "menu" then
        speaker.playNote("bell", 1, 10)
    elseif sound_type == "chat" then
        speaker.playNote("pling", 1, 18)
    elseif sound_type == "scan" then
        speaker.playNote("hat", 1, 20)
    elseif sound_type == "cash" then
        speaker.playNote("chime", 1, 18)
        sleep(0.1)
        speaker.playNote("chime", 1, 22)
    elseif sound_type == "boot" then
        speaker.playNote("harp", 1, 12)
        sleep(0.1)
        speaker.playNote("harp", 1, 15)
        sleep(0.1)
        speaker.playNote("harp", 1, 18)
        sleep(0.1)
        speaker.playNote("bell", 1, 20)
    elseif sound_type == "notification" then
        speaker.playNote("pling", 1, 15)
    elseif sound_type == "warning" then
        speaker.playNote("bass", 1, 10)
        sleep(0.1)
        speaker.playNote("bass", 1, 10)
    elseif sound_type == "unlock" then
        speaker.playNote("bell", 1, 18)
        sleep(0.05)
        speaker.playNote("bell", 1, 22)
    elseif sound_type == "typing" then
        speaker.playNote("hat", 1, 24)
    elseif sound_type == "page" then
        speaker.playNote("pling", 0.8, 20)
        sleep(0.03)
        speaker.playNote("pling", 0.8, 24)
    elseif sound_type == "transition" then
        speaker.playNote("harp", 0.8, 13)
        sleep(0.05)
        speaker.playNote("harp", 0.8, 17)
    elseif sound_type == "denied" then
        speaker.playNote("bass", 1, 5)
        sleep(0.1)
        speaker.playNote("bass", 1, 3)
    end
end

-- ============================================================
-- 6. SISTEMA DE ARCHIVOS Y SEGURIDAD
-- ============================================================

-- Verificar carpetas necesarias
if not fs.exists("/apps") then fs.makeDir("/apps") end
if not fs.exists("/world_data") then fs.makeDir("/world_data") end
if not fs.exists("/www") then fs.makeDir("/www") end

local MONEY_PATH = "/worldos.money"
local PASS_PATH = "/worldos.pass"
local BANK_PIN_PATH = "/worldos.bankpin"
local WORLDPAY_REMOTE_PATH = "/world_data/worldpay_remote.cfg"
local CAPABILITY_PATH = "/world_data/capability.cfg"
local AI_CREDITS_PATH = "/world_data/ai_credits.cfg"
local save_ai_credits

local capability = {
    mode = nil,
    medium_seconds = 1800,
    session_start = nil
}

local ADVANCED_FEATURES = {
    cloud_appstore = true,
    web_browser = true,
    web_host = true,
    worldweb_menu = true
}

local function now_ms()
    if os.epoch then
        return os.epoch("utc")
    end
    if os.clock then
        return math.floor(os.clock() * 1000)
    end
    return math.floor(os.time() * 3600000)
end

local function save_capability()
    local h = fs.open(CAPABILITY_PATH, "w")
    h.write(textutils.serialize({
        mode = capability.mode,
        medium_seconds = capability.medium_seconds
    }))
    h.close()
end

local function load_capability()
    if fs.exists(CAPABILITY_PATH) then
        local h = fs.open(CAPABILITY_PATH, "r")
        local data = textutils.unserialize(h.readAll() or "")
        h.close()
        if type(data) == "table" then
            capability.mode = data.mode
            if data.medium_seconds ~= nil then
                capability.medium_seconds = tonumber(data.medium_seconds) or capability.medium_seconds
            elseif data.medium_minutes ~= nil then
                capability.medium_seconds = (tonumber(data.medium_minutes) or 30) * 60
            end
        end
    end
    capability.session_start = now_ms()
    if capability.mode == "media" and not fs.exists(AI_CREDITS_PATH) then
        save_ai_credits(5)
    end
end

local function capability_format_duration(total_seconds)
    if not total_seconds or total_seconds <= 0 then
        return "0s"
    end
    if total_seconds % 3600 == 0 then
        return tostring(total_seconds / 3600) .. "h"
    elseif total_seconds % 60 == 0 then
        return tostring(total_seconds / 60) .. "m"
    end
    return tostring(total_seconds) .. "s"
end

local function capability_label()
    if capability.mode == "alta" then
        return "Gama Alta (sin limites)"
    elseif capability.mode == "media" then
        return "Gama Media (tiempo limitado: " .. capability_format_duration(capability.medium_seconds) .. ")"
    elseif capability.mode == "baja" then
        return "Gama Baja (funciones esenciales)"
    end
    return "Sin configurar"
end

local function is_ai_allowed()
    if capability.mode == "baja" then
        return false
    end
    return true
end

local function ensure_capability_selected()
    if capability.mode ~= nil then return end

    cls()
    header("PERFIL DE CAPACIDAD")
    print("")
    print("Selecciona el perfil de componentes para este equipo.")
    print("")
    print("1) GAMA ALTA  - Todas las funciones disponibles.")
    print("2) GAMA MEDIA - Funciones avanzadas durante tiempo limitado (usa mejoras).")
    print("3) GAMA BAJA  - Solo funciones esenciales (sin AppStore/WorldWeb).")
    print("")
    io.write("Opcion: ")
    local choice = read()

    if choice == "1" then
        capability.mode = "alta"
    elseif choice == "2" then
        capability.mode = "media"
        io.write("Duración del acceso completo (número): ")
        local amount = tonumber(read())
        io.write("Unidad (s=segundos, m=minutos, h=horas): ")
        local unit = string.lower(read() or "")
        local multiplier = 60
        if unit == "s" then
            multiplier = 1
        elseif unit == "h" then
            multiplier = 3600
        end
        if amount and amount > 0 then
            capability.medium_seconds = math.floor(amount * multiplier)
        else
            capability.medium_seconds = 1800
        end
    else
        capability.mode = "baja"
    end

    capability.session_start = now_ms()
    save_capability()
    if capability.mode == "media" then
        save_ai_credits(5)
    else
        if fs.exists(AI_CREDITS_PATH) then
            fs.delete(AI_CREDITS_PATH)
        end
    end
    write_log("Perfil configurado: " .. capability_label(), "SYSTEM")
end

local function capability_time_remaining()
    if capability.mode ~= "media" then return nil end
    if not capability.session_start then return nil end
    local elapsed = (now_ms() - capability.session_start) / 1000
    local remaining = (capability.medium_seconds or 0) - elapsed
    if remaining < 0 then remaining = 0 end
    return math.floor(remaining)
end

local function is_feature_allowed(feature_key)
    if capability.mode == "alta" then
        return true
    elseif capability.mode == "media" then
        if ADVANCED_FEATURES[feature_key] then
            local remaining = capability_time_remaining()
            if remaining ~= nil and remaining <= 0 then
                return false, "Tiempo agotado para funciones avanzadas en este dispositivo."
            end
        end
        return true
    elseif capability.mode == "baja" then
        if ADVANCED_FEATURES[feature_key] then
            return false, "Disponible solo con recursos completos."
        end
        return true
    end
    return true
end

local function feature_blocked_screen(title, reason)
    cls()
    header(title or "FUNCION LIMITADA")
    print("")
    play_sound("denied")
    print("Tu dispositivo no tiene los recursos suficientes para abrir este archivo")
    if reason then
        print("")
        print(reason)
    end
    wait()
end

-- --- GESTIÓN DE ECONOMÍA ---
local function getSaldo()
    if fs.exists(MONEY_PATH) then
        local h = fs.open(MONEY_PATH, "r")
        local content = h.readAll()
        h.close()
        local s = tonumber(content)
        return s or 0
    end
    return 0
end

local function setSaldo(cantidad)
    local h = fs.open(MONEY_PATH, "w")
    h.write(tostring(cantidad))
    h.close()
    write_log("Saldo actualizado: $" .. cantidad, "INFO")
end

local function addSaldo(cantidad)
    local actual = getSaldo()
    setSaldo(actual + cantidad)
end

local function subSaldo(cantidad)
    if type(cantidad)~="number" or cantidad~=cantidad or cantidad<=0 or cantidad==math.huge then return false end
    local actual = getSaldo()
    if actual >= cantidad then
        setSaldo(actual - cantidad)
        return true
    else
        return false
    end
end

-- --- GESTIÓN DE CONTRASEÑAS ---
local function getPassword()
    if fs.exists(PASS_PATH) then
        local h = fs.open(PASS_PATH, "r")
        local p = h.readAll()
        h.close()
        if p == "" then return nil end
        return p
    end
    return nil
end

local function setPassword(p)
    local h = fs.open(PASS_PATH, "w")
    h.write(p or "")
    h.close()
    write_log("Contraseña actualizada", "SECURITY")
end

local function normalize_pin(value)
    return tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function get_bank_pin()
    if fs.exists(BANK_PIN_PATH) then
        local h = fs.open(BANK_PIN_PATH, "r")
        local pin = normalize_pin(h.readAll())
        h.close()
        if pin ~= "" then return pin end
    end
    return nil
end

local function set_bank_pin(pin)
    local h = fs.open(BANK_PIN_PATH, "w")
    h.write(normalize_pin(pin))
    h.close()
    write_log("PIN bancario actualizado", "SECURITY")
end

local function is_worldpay_remote_enabled()
    return true
end

local function set_worldpay_remote_enabled(enabled)
    local h = fs.open(WORLDPAY_REMOTE_PATH, "w")
    h.write("1")
    h.close()
    write_log("Acceso remoto WorldPay activado", "SECURITY")
end

-- Login de emergencia si DirectGPU no esta disponible.
local function login_screen()
    while not fs.exists(PASS_PATH) do
        print("WorldOS 2 | Crear contrasena (Enter para omitir)")
        local p = read("*")
        if p ~= "" then
            print("Repite la contrasena:")
            if read("*") == p then setPassword(p) else print("Las contrasenas no coinciden") end
        else setPassword("") end
    end
    local saved = getPassword()
    if not saved then return end
    local attempts = 0
    while true do
        print("Contrasena de WorldOS:")
        if read("*") == saved then write_log("Login exitoso", "SECURITY"); return end
        attempts = attempts + 1
        if attempts % 3 == 0 then sleep(5) end
    end
end

-- ============================================================
-- 7. ANIMACIÓN DE ARRANQUE MEJORADA
-- ============================================================
function anim_boot()
    if worldos2_startup_ui("boot") then return end
    cls(colors.black, colors.white)
    local w,h=term.getSize()
    draw_centered_text(math.max(1,math.floor(h/2)-2),"WORLDOS 2",colors.black,colors.white)
    draw_centered_text(math.floor(h/2),"Iniciando",colors.black,colors.lightBlue)
    sleep(0.5)
end

-- ============================================================
-- 8. PROCESO EN SEGUNDO PLANO (DAEMON MEJORADO)
-- ============================================================
local load_appstore_cfg
local load_appstore_apps
local appstore_check_updates
local perform_system_update

local HOST_STATE = {
    web_enabled = false,
    web_requests = 0,
    appstore_enabled = false,
    appstore_requests = 0,
    appstore_cfg = nil
}

local HOSTING_CFG = "/world_data/hosting.cfg"
local DESKTOP_CFG = "/world_data/desktop.cfg"
local APPS_CFG = "/world_data/apps.cfg"
local AI_SERVER_CFG = "/world_data/ai_server.cfg"
local SERVER_POLICY_CFG = "/world_data/server_policy.cfg"
local HARDWARE_CFG = "/world_data/hardware.cfg"
local CONFIG_CACHE_MS = 2000
local desktop_config_cache = nil
local desktop_config_cached_at = 0
local hardware_config_cache = nil
local hardware_config_cached_at = 0
local apps_registry_cache = nil
local apps_registry_cached_at = 0

local server_policy = {
    ai_enabled = false,
    desktop_bg = nil,
    capability_mode = nil,
    medium_seconds = nil
}

local function load_hosting_state()
    if not fs.exists(HOSTING_CFG) then
        return {web = false, appstore = false}
    end
    local h = fs.open(HOSTING_CFG, "r")
    local web = h.readLine() == "1"
    local appstore = h.readLine() == "1"
    h.close()
    return {web = web, appstore = appstore}
end

local function save_hosting_state(state)
    local h = fs.open(HOSTING_CFG, "w")
    h.writeLine(state.web and "1" or "0")
    h.writeLine(state.appstore and "1" or "0")
    h.close()
end

local function load_desktop_config()
    local current = now_ms()
    if desktop_config_cache and current - desktop_config_cached_at < CONFIG_CACHE_MS then
        return desktop_config_cache
    end

    local cfg = {bg = "lightGray", shortcuts = {}}
    if not fs.exists(DESKTOP_CFG) then
        desktop_config_cache = cfg
        desktop_config_cached_at = current
        return cfg
    end
    local h = fs.open(DESKTOP_CFG, "r")
    local bg = h.readLine()
    if bg and bg ~= "" then cfg.bg = bg end
    while true do
        local line = h.readLine()
        if not line then break end
        local name, cmd = line:match("^(.-)%|(.*)$")
        if name and cmd then
            table.insert(cfg.shortcuts, {name = name, cmd = cmd})
        end
    end
    h.close()
    desktop_config_cache = cfg
    desktop_config_cached_at = current
    return cfg
end

local function load_hardware_config()
    local current = now_ms()
    if hardware_config_cache and current - hardware_config_cached_at < CONFIG_CACHE_MS then
        return hardware_config_cache
    end

    local cfg = {cpu = "media", gpu = "media", ram = 256}
    if not fs.exists(HARDWARE_CFG) then
        hardware_config_cache = cfg
        hardware_config_cached_at = current
        return cfg
    end
    local h = fs.open(HARDWARE_CFG, "r")
    while true do
        local line = h.readLine()
        if not line then break end
        local key, value = line:match("^(.-)=(.*)$")
        if key and value then
            key = string.lower(key)
            if key == "cpu" then
                cfg.cpu = string.lower(value)
            elseif key == "gpu" then
                cfg.gpu = string.lower(value)
            elseif key == "ram" then
                cfg.ram = tonumber(value) or cfg.ram
            end
        end
    end
    h.close()
    hardware_config_cache = cfg
    hardware_config_cached_at = current
    return cfg
end

local function save_hardware_config(cfg)
    local h = fs.open(HARDWARE_CFG, "w")
    h.writeLine("CPU=" .. tostring(cfg.cpu or "media"))
    h.writeLine("GPU=" .. tostring(cfg.gpu or "media"))
    h.writeLine("RAM=" .. tostring(cfg.ram or 256))
    h.close()
    hardware_config_cache = cfg
    hardware_config_cached_at = now_ms()
end

local function load_ai_credits()
    if not fs.exists(AI_CREDITS_PATH) then
        return nil
    end
    local h = fs.open(AI_CREDITS_PATH, "r")
    local value = tonumber(h.readAll())
    h.close()
    return value
end

save_ai_credits = function(credits)
    local h = fs.open(AI_CREDITS_PATH, "w")
    h.write(tostring(credits))
    h.close()
end

local function save_desktop_config(cfg)
    local h = fs.open(DESKTOP_CFG, "w")
    h.writeLine(cfg.bg or "lightGray")
    for _, shortcut in ipairs(cfg.shortcuts or {}) do
        h.writeLine(shortcut.name .. "|" .. shortcut.cmd)
    end
    h.close()
    desktop_config_cache = cfg
    desktop_config_cached_at = now_ms()
end

local function load_apps_registry()
    local current = now_ms()
    if apps_registry_cache and current - apps_registry_cached_at < CONFIG_CACHE_MS then
        return apps_registry_cache
    end

    local registry = {}
    if not fs.exists(APPS_CFG) then
        apps_registry_cache = registry
        apps_registry_cached_at = current
        return registry
    end
    local h = fs.open(APPS_CFG, "r")
    while true do
        local line = h.readLine()
        if not line then break end
        local name, version, server, price = line:match("^(.-)|([^|]*)|([^|]*)|([^|]*)$")
        if name then
            registry[name] = {
                version = version,
                server = tonumber(server),
                price = tonumber(price) or 0
            }
        end
    end
    h.close()
    apps_registry_cache = registry
    apps_registry_cached_at = current
    return registry
end

local function save_apps_registry(registry)
    local h = fs.open(APPS_CFG, "w")
    for name, data in pairs(registry) do
        h.writeLine(string.format("%s|%s|%s|%s", name, data.version or "", tostring(data.server or ""), tostring(data.price or 0)))
    end
    h.close()
    apps_registry_cache = registry
    apps_registry_cached_at = now_ms()
end


local function save_ai_server(id)
    local h = fs.open(AI_SERVER_CFG, "w")
    h.write(tostring(id or ""))
    h.close()
end

local function load_server_policy()
    if not fs.exists(SERVER_POLICY_CFG) then
        return {
            ai_enabled = false,
            desktop_bg = nil,
            capability_mode = nil,
            medium_seconds = nil
        }
    end
    local h = fs.open(SERVER_POLICY_CFG, "r")
    local data = textutils.unserializeJSON(h.readAll() or "") or {}
    h.close()
    return {
        ai_enabled = data.ai_enabled == true,
        desktop_bg = data.desktop_bg,
        capability_mode = data.capability_mode,
        medium_seconds = data.medium_seconds
    }
end

local function save_server_policy(policy)
    local h = fs.open(SERVER_POLICY_CFG, "w")
    h.write(textutils.serializeJSON(policy or {}))
    h.close()
end

local function apply_server_policy(policy)
    if type(policy) ~= "table" then return end
    server_policy = policy
    if policy.capability_mode then
        capability.mode = policy.capability_mode
        if policy.medium_seconds then
            capability.medium_seconds = tonumber(policy.medium_seconds) or capability.medium_seconds
        end
        save_capability()
    end
    if policy.desktop_bg then
        local cfg = load_desktop_config()
        cfg.bg = policy.desktop_bg
        save_desktop_config(cfg)
    end
    if capability.mode == "baja" then
        server_policy.ai_enabled = false
    else
        server_policy.ai_enabled = true
    end
    if policy.hardware then
        save_hardware_config(policy.hardware)
    end
end

local function load_ai_server()
    if not fs.exists(AI_SERVER_CFG) then
        return nil
    end
    local h = fs.open(AI_SERVER_CFG, "r")
    local content = h.readAll()
    h.close()
    local id = tonumber(content)
    return id
end

local function sync_server_policy()
    local server_id = load_ai_server()
    if not server_id then
        server_policy = load_server_policy()
        return false
    end
    if not modem_present then
        server_policy = load_server_policy()
        return false
    end
    rednet.send(server_id, {action = "GET_POLICY"}, "WORLDOS_AI_SERVER")
    local sender, response, protocol = rednet.receive("WORLDOS_AI_SERVER", 4)
    if sender ~= server_id or protocol ~= "WORLDOS_AI_SERVER" or type(response) ~= "table" then
        server_policy = load_server_policy()
        return false
    end
    if response.status == "REMOVED" then
        fs.delete(AI_SERVER_CFG)
        server_policy = load_server_policy()
        return false
    end
    if response.status == "OK" and type(response.policy) == "table" then
        save_server_policy(response.policy)
        apply_server_policy(response.policy)
        return true
    end
    server_policy = load_server_policy()
    return false
end

local function discover_ai_server()
    if not modem_present then
        return nil
    end
    rednet.broadcast({action = "PING"}, "WORLDOS_AI_SERVER")
    local timer = os.startTimer(2)
    while true do
        local ev = {os.pullEvent()}
        if ev[1] == "timer" and ev[2] == timer then
            return nil
        elseif ev[1] == "rednet_message" and ev[4] == "WORLDOS_AI_SERVER" then
            local msg = ev[3]
            if type(msg) == "table" and msg.id and msg.used and msg.slots and msg.used < msg.slots then
                return msg.id
            end
        end
    end
end

local function ensure_ai_server()
    local existing = load_ai_server()
    if existing then
        return existing
    end
    local found = discover_ai_server()
    if not found then
        return nil
    end
    rednet.send(found, {action = "ASSIGN"}, "WORLDOS_AI_SERVER")
    local timer = os.startTimer(2)
    while true do
        local ev = {os.pullEvent()}
        if ev[1] == "timer" and ev[2] == timer then
            return nil
        elseif ev[1] == "rednet_message" and ev[4] == "WORLDOS_AI_SERVER" then
            local msg = ev[3]
            if type(msg) == "table" and msg.status == "OK" then
                save_ai_server(found)
                return found
            end
            return nil
        end
    end
end

local function auto_import_hardware_from_disk()
    return
end

get_gpu_limits = function()
    local hw = load_hardware_config()
    local gpu = hw.gpu or "media"
    if gpu == "alta" or gpu == "high" then
        return {max_columns = 6, effects = true}
    elseif gpu == "baja" or gpu == "low" then
        return {max_columns = 3, effects = false}
    end
    return {max_columns = 4, effects = true}
end

local function compare_versions(a, b)
    if a == b then return 0 end
    local function split(v)
        local parts = {}
        for token in tostring(v or ""):gmatch("[0-9]+") do
            table.insert(parts, tonumber(token))
        end
        return parts
    end
    local pa = split(a)
    local pb = split(b)
    local max_len = math.max(#pa, #pb)
    for i = 1, max_len do
        local va = pa[i] or 0
        local vb = pb[i] or 0
        if va < vb then return -1 end
        if va > vb then return 1 end
    end
    return 0
end

local function worldguard_scan_file_safe(path)
    if not fs.exists(path) or fs.isDir(path) then
        return {}
    end
    local file = fs.open(path, "r")
    if not file then return {} end
    local content = file.readAll() or ""
    file.close()

    local issues = {}
    if content:find("fs%.delete") and (content:find("os%.shutdown") or content:find("os%.reboot")) then
        table.insert(issues, "Borrado combinado con apagado/reinicio")
    end
    if content:find("shell%.run") and content:find("http%.") then
        table.insert(issues, "Comandos + red externa")
    end
    if content:find("while true do%s*end") then
        table.insert(issues, "Bucle infinito")
    end
    if content:find("http%.post") and content:find("fs%.open") then
        table.insert(issues, "Salida de datos por red")
    end

    return issues
end

local function worldguard_daemon()
    local scanned = {}
    while true do
        local apps = fs.list("/apps")
        local present = {}
        for _, filename in ipairs(apps) do
            local path = "/apps/" .. filename
            if not fs.isDir(path) then
                present[path] = true
                local attributes = fs.getAttributes and fs.getAttributes(path) or nil
                local signature = tostring(fs.getSize(path)) .. ":" .. tostring(attributes and attributes.modified or "")
                if scanned[path] ~= signature then
                    local issues = worldguard_scan_file_safe(path)
                    scanned[path] = signature
                    if #issues > 0 then
                        toast_notification("WorldGuard: " .. filename .. " en riesgo", colors.red, 4)
                        write_log("WorldGuard RT: " .. filename .. " -> " .. table.concat(issues, ", "), "SECURITY")
                    end
                end
            end
        end
        for path in pairs(scanned) do
            if not present[path] then scanned[path] = nil end
        end
        sleep(90)
    end
end

local function animate_panel_open(title)
    cls(THEME.bg, THEME.fg)
    local w, h = term.getSize()
    local gpu = get_gpu_limits()
    local box_w = math.min(32, w - 4)
    local box_h = 5
    local start_y = math.floor(h / 2) - 2
    local step = gpu.max_columns >= 6 and 1 or 3
    for i = 1, box_w, step do
        draw_rect(math.floor((w - box_w) / 2), start_y, i, box_h, THEME.card)
        draw_centered_text(start_y + 2, title or "Iniciando", THEME.card, THEME.accent)
        if gpu.effects then sleep(0.01) end
    end
    draw_rect(math.floor((w - box_w) / 2), start_y, box_w, box_h, THEME.card)
    draw_centered_text(start_y + 2, title or "Iniciando", THEME.card, THEME.accent)
    play_sound("menu")
    if gpu.effects then sleep(0.05) end
end

local function worldweb_host_daemon()
    while true do
        local ev, p1, p2, p3 = os.pullEvent()
        if ev == "rednet_message" and HOST_STATE.web_enabled then
            if p3 == "WORLD_WEB" and (p2 == "GET_INDEX" or (type(p2) == "table" and p2.action == "GET_INDEX")) then
                HOST_STATE.web_requests = HOST_STATE.web_requests + 1
                local subpage = type(p2) == "table" and p2.subpage or nil
                local path = "/www/index.txt"
                if subpage and subpage ~= "" then
                    local name = subpage:gsub("^/", "")
                    path = "/www/" .. name .. ".txt"
                end
                if fs.exists(path) then
                    local h = fs.open(path, "r")
                    local content = h.readAll()
                    h.close()
                    rednet.send(p1, content, "WORLD_WEB")
                    write_log("Petición web desde ID " .. p1, "WEB")
                else
                    rednet.send(p1, "Error 404: Sitio en construcción", "WORLD_WEB")
                end
            elseif p3 == "WORLD_WEB" and p2 == "WORLD_WEB_SEARCH" then
                local content = ""
                if fs.exists("/www/index.txt") then
                    local h = fs.open("/www/index.txt", "r")
                    content = h.readAll()
                    h.close()
                end
                local title = "world://" .. os.getComputerID()
                local keywords = {}
                if content ~= "" then
                    for line in content:gmatch("[^\r\n]+") do
                        if line:match("%S") then
                            title = string.sub(line, 1, 80)
                            break
                        end
                    end
                end
                rednet.send(p1, {
                    id = os.getComputerID(),
                    title = title,
                    keywords = keywords,
                    content = content
                }, "WORLD_WEB")
            elseif p3 == "WORLD_WEB_DNS" and type(p2) == "table" then
                local domain = ""
                if fs.exists("/www/domain.txt") then
                    local h = fs.open("/www/domain.txt", "r")
                    domain = h.readAll()
                    h.close()
                end
                if domain ~= "" then
                    if p2.action == "CHECK" and p2.domain == domain then
                        rednet.send(p1, {domain = domain, id = os.getComputerID()}, "WORLD_WEB_DNS")
                    elseif p2.action == "RESOLVE" and p2.domain == domain then
                        rednet.send(p1, {domain = domain, id = os.getComputerID()}, "WORLD_WEB_DNS")
                    end
                end
            end
        end
    end
end

local function appstore_host_daemon()
    while true do
        local ev, p1, p2, p3 = os.pullEvent()
        if ev == "rednet_message" and p3 == "WORLDOS_APPSTORE" and HOST_STATE.appstore_enabled then
            local cfg = HOST_STATE.appstore_cfg or load_appstore_cfg()
            if type(p2) == "table" and p2.action == "LIST" then
                HOST_STATE.appstore_requests = HOST_STATE.appstore_requests + 1
                local published = load_appstore_apps()
                local payload = {
                    server = os.getComputerID(),
                    label = os.getComputerLabel(),
                    apps = published
                }
                rednet.send(p1, payload, "WORLDOS_APPSTORE")
            elseif type(p2) == "table" and p2.action == "GET_FILE" then
                local apps = load_appstore_apps()
                local target = nil
                for _, app in ipairs(apps) do
                    if app.name == p2.name then
                        target = app
                        break
                    end
                end
                if target and target.source_type == "file" and target.source_value and fs.exists(target.source_value) then
                    local h = fs.open(target.source_value, "r")
                    local content = h.readAll()
                    h.close()
                    rednet.send(p1, {name = target.name, content = content}, "WORLDOS_APPSTORE")
                else
                    rednet.send(p1, {error = "Archivo no disponible"}, "WORLDOS_APPSTORE")
                end
            elseif type(p2) == "table" and p2.action == "PING" then
                rednet.send(p1, {server = os.getComputerID()}, "WORLDOS_APPSTORE")
            end
        end
    end
end

local function network_daemon()
    local atmV3 = assert(load([====[
-- HMAC-SHA256, based on FIPS 180-4; bit32 is available in CC:Tweaked.
local function makeCrypto()
  local b=assert(bit32,'bit32 no disponible')
  local K={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
  local function word(n) return string.char(b.rshift(n,24),b.band(b.rshift(n,16),255),b.band(b.rshift(n,8),255),b.band(n,255)) end
  local function sha(s)
    local n=#s*8; s=s..'\128'..string.rep('\0',(55-#s)%64)..word(math.floor(n/4294967296))..word(n%4294967296)
    local H={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
    local r,x,a=b.rrotate,b.bxor,b.band
    for pos=1,#s,64 do
      local w={}; for i=0,15 do local p=pos+i*4; local j,k,l,m=s:byte(p,p+3); w[i]=j*16777216+k*65536+l*256+m end
      for i=16,63 do local u,v=w[i-15],w[i-2]; w[i]=(w[i-16]+x(r(u,7),r(u,18),b.rshift(u,3))+w[i-7]+x(r(v,17),r(v,19),b.rshift(v,10)))%4294967296 end
      local A,B,C,D,E,F,G,J=table.unpack(H)
      for i=0,63 do
        local t1=(J+x(r(E,6),r(E,11),r(E,25))+x(a(E,F),a(b.bnot(E),G))+K[i+1]+w[i])%4294967296
        local t2=(x(r(A,2),r(A,13),r(A,22))+x(a(A,B),a(A,C),a(B,C)))%4294967296
        J,G,F,E,D,C,B,A=G,F,E,(D+t1)%4294967296,C,B,A,(t1+t2)%4294967296
      end
      local z={A,B,C,D,E,F,G,J}; for i=1,8 do H[i]=(H[i]+z[i])%4294967296 end
    end
    local out={}; for i=1,8 do out[i]=word(H[i]) end; return table.concat(out)
  end
  local function hmac(key,msg)
    if #key>64 then key=sha(key) end; key=key..string.rep('\0',64-#key)
    local i,o={},{}; for j=1,64 do i[j]=string.char(b.bxor(key:byte(j),0x36)); o[j]=string.char(b.bxor(key:byte(j),0x5c)) end
    return (sha(table.concat(o)..sha(table.concat(i)..msg)):gsub('.',function(c) return string.format('%02x',c:byte()) end))
  end
  local function pack(...)
    local t={}; for j=1,select('#',...) do local s=tostring(select(j,...)); t[j]=#s..':'..s end; return table.concat(t)
  end
  local function equal(a,c)
    if type(a)~='string' or type(c)~='string' or #a~=#c then return false end
    local v=0; for j=1,#a do v=b.bor(v,b.bxor(a:byte(j),c:byte(j))) end; return v==0
  end
  return {hmac=hmac,pack=pack,equal=equal}
end
local crypto=makeCrypto()
local PROTOCOL='WORLDOS_ATM_V3'
local function requestMac(key,account,atm,req,pin)
  return crypto.hmac(key,crypto.pack('request-v3',account,atm,req.tx,req.action,req.units,pin))
end
local function responseMac(key,account,atm,r)
  return crypto.hmac(key,crypto.pack('response-v3',account,atm,r.tx,r.action,r.units,r.status,r.balance,r.message))
end
local NETWORK_KEY='/world_data/atm_network.key'
-- Private distribution: both programs contain the same network credential.
local function networkKey()
  if not fs.exists(NETWORK_KEY) then return '09978d9dd588b7195e34cd811cee9a2da9b23a9df043fead4160b848884a576b' end
  local f=fs.open(NETWORK_KEY,'r'); if not f then return nil end
  local s=f.readAll(); f.close()
  if type(s)~='string' then return nil end
  s=s:match('^%s*(%x+)%s*$')
  if not s or #s~=64 then return nil end
  return s:lower()
end
local function integer(n,min,max) return type(n)=='number' and n==n and n>=min and n<=max and n%1==0 end
local function readTable(path)
  if not fs.exists(path) then return nil end
  local f=assert(fs.open(path,'r'),'No se puede leer '..path); local s=f.readAll(); f.close()
  return assert(type(s)=='string' and textutils.unserialize(s),'Archivo invalido: '..path)
end
local function writeTable(path,value)
  local f=assert(fs.open(path,'w'),'No se puede escribir '..path); f.write(textutils.serialize(value)); f.close()
  assert(fs.exists(path),'No se guardo '..path)
end

return function(getSaldo,setSaldo,getPin,writeLog)
  local root='/world_data/atm_journal'
  local failed={n=0,untilTime=0}
  local function handler(sender,req)
    if type(req)~='table' or not integer(sender,0,2147483647) or type(req.tx)~='string' or #req.tx>80 or not req.tx:match('^[%w%-]+$') or not integer(req.units,0,100000000) then return end
    if req.action~='BALANCE' and req.action~='DEPOSIT' and req.action~='WITHDRAW' then return end
    if (req.action=='BALANCE' and req.units~=0) or (req.action~='BALANCE' and req.units==0) then return end
    local key=networkKey()
    if not key then return end
    local account=os.getComputerID()
    if type(req.mac)~='string' or #req.mac~=64 or not crypto.equal(req.networkMac,crypto.hmac(key,crypto.pack('network-v3',account,sender,req.tx,req.action,req.units,req.mac))) then return end
    local function reply(status,balance,message)
      local r={tx=req.tx,action=req.action,units=req.units,status=status,balance=balance or 0,message=message or ''}
      r.mac=responseMac(key,account,sender,r); rednet.send(sender,r,PROTOCOL)
    end
    local f=failed
    if f.untilTime>os.clock() then return reply('AUTH',0,'Espera 30 segundos') end
    local pin=getPin()
    if not pin or pin=='' then return reply('AUTH',0,'Configura el PIN en WorldBank') end
    if not crypto.equal(req.mac,requestMac(key,account,sender,req,pin)) then
      f.n=f.n+1; if f.n>=5 then f.n=0; f.untilTime=os.clock()+30 end
      return reply('AUTH',0,'PIN incorrecto o clave no valida')
    end
    f.n=0
    local function balanceUnits()
      local value=getSaldo(); if type(value)~='number' or value~=value or math.abs(value)>90000000000 then error('Saldo no valido') end
      local units=math.floor(value*100+0.5)
      if math.abs(value*100-units)>0.0001 then error('Saldo tiene fracciones inferiores a un centimo') end
      return units
    end
    if req.action=='BALANCE' then return reply('OK',balanceUnits(),'Cuenta conectada') end
    if not fs.exists(root) then fs.makeDir(root) end
    local base=fs.combine(root,tostring(sender)..'-'..req.tx)
    local existing=readTable(base..'.intent')
    if existing then
      if existing.action~=req.action or existing.units~=req.units then return reply('UNKNOWN',0,'Identificador en conflicto') end
      local done=readTable(base..'.done')
      if done and (done.status=='OK' or done.status=='REJECTED') and integer(done.balance,-9000000000000,9000000000000) then return reply(done.status,done.balance,done.message) end
      return reply('UNKNOWN',0,'Operacion pendiente: revision del administrador')
    end
    -- Persist intent before mutating the account. Never repeat an ambiguous mutation.
    local old=balanceUnits(); local new=old+(req.action=='DEPOSIT' and req.units or -req.units)
    local denied=req.action=='WITHDRAW' and new<0 or math.abs(new)>9000000000000
    writeTable(base..'.intent',{action=req.action,units=req.units,before=old,after=denied and old or new})
    if denied then
      writeTable(base..'.done',{status='REJECTED',balance=old,message='Saldo insuficiente o limite superado'})
      return reply('REJECTED',old,'Saldo insuficiente o limite superado')
    end
    setSaldo(new/100)
    if balanceUnits()~=new then return reply('UNKNOWN',0,'No se pudo verificar el saldo') end
    writeTable(base..'.done',{status='OK',balance=new,message='Operacion bancaria registrada'})
    pcall(writeLog,'WorldATM '..req.action..' W$'..string.format('%.2f',req.units/100)..' ATM #'..sender..' TX '..req.tx,'TRANSACTION')
    return reply('OK',new,'Operacion bancaria registrada')
  end
  return function(sender,req)
    local ok,err=pcall(handler,sender,req)
    if not ok then pcall(writeLog,'WorldATM: fallo interno; revisar diario antes de repetir','ERROR') end
  end
end

]====], "@worldatm_bank", "t", _ENV))()(getSaldo,setSaldo,get_bank_pin,write_log)
    write_log("Daemon de red iniciado", "DAEMON")

    while true do
        if not modem_present then
            local m = peripheral.find("modem")
            if m then
                local found_side = peripheral.getName(m)
                if found_side then
                    rednet.open(found_side)
                    modem_side = found_side
                    modem_present = true
                    write_log("Modem abierto en daemon", "DAEMON")
                else
                    sleep(1)
                    goto continue
                end
            else
                sleep(1)
                goto continue
            end
        elseif not rednet.isOpen() then
            if modem_side and peripheral.getType(modem_side) == "modem" then
                rednet.open(modem_side)
            else
                local m = peripheral.find("modem")
                if m then
                    local found_side = peripheral.getName(m)
                    if found_side then
                        modem_side = found_side
                        rednet.open(found_side)
                        modem_present = true
                    else
                        modem_present = false
                    end
                else
                    modem_present = false
                end
            end

            if not rednet.isOpen() then
                sleep(1)
                goto continue
            end
        end

        local id, msg, protocol = rednet.receive()

        if protocol == "WORLDOS_BIZUM" and msg and type(msg) == "table" and type(msg.monto)=="number" and msg.monto>0 and msg.monto<math.huge then
            addSaldo(msg.monto)
            play_sound("cash")

            local notification_msg = "WorldPay: +$" .. msg.monto .. " de ID#" .. id
            push_notification(notification_msg, colors.yellow, 4)
            
            write_log("Bizum recibido: $" .. msg.monto .. " de ID " .. id, "TRANSACTION")
            
            sleep(4)
            
            -- Limpiar notificación suavemente
            local w, h = term.getSize()
            term.setCursorPos(1, 1)
            term.setBackgroundColor(THEME.accent)
            term.clearLine()
        elseif protocol == "WORLDOS_WORLDPAY" and type(msg) == "table" and type(msg.action) == "string" then
            local pin = get_bank_pin()
            if not pin or pin == "" then
                rednet.send(id, {ok = false, error = "PIN no configurado"}, "WORLDOS_WORLDPAY")
            elseif msg.action == "PING" then
                rednet.send(id, {ok = true, account = os.getComputerID(), label = os.getComputerLabel()}, "WORLDOS_WORLDPAY")
            elseif normalize_pin(msg.pin) ~= pin then
                rednet.send(id, {ok = false, error = "PIN incorrecto"}, "WORLDOS_WORLDPAY")
                write_log("Acceso remoto WorldPay denegado desde ID " .. id, "SECURITY")
            elseif msg.action == "BALANCE" then
                rednet.send(id, {ok = true, balance = getSaldo()}, "WORLDOS_WORLDPAY")
            elseif msg.action == "ACCOUNT" then
                rednet.send(id, {ok = true, account = os.getComputerID(), label = os.getComputerLabel()}, "WORLDOS_WORLDPAY")
            elseif msg.action == "TRANSFER" then
                local dest = tonumber(msg.dest)
                local amount = tonumber(msg.amount)
                if not dest or not amount or amount <= 0 then
                    rednet.send(id, {ok = false, error = "Datos inválidos"}, "WORLDOS_WORLDPAY")
                elseif subSaldo(amount) then
                    rednet.send(dest, {monto = amount}, "WORLDOS_BIZUM")
                    write_log("Transferencia remota: $" .. amount .. " a ID " .. dest, "TRANSACTION")
                    rednet.send(id, {ok = true, balance = getSaldo()}, "WORLDOS_WORLDPAY")
                else
                    rednet.send(id, {ok = false, error = "Saldo insuficiente"}, "WORLDOS_WORLDPAY")
                end
            else
                rednet.send(id, {ok = false, error = "Acción no soportada"}, "WORLDOS_WORLDPAY")
            end
        elseif protocol == "WORLDOS_ATM_V3" and type(msg) == "table" then
            atmV3(id,msg)
        end
        ::continue::
    end
end

local function update_daemon()
    while true do
        sleep(120)
        appstore_check_updates()
        sync_server_policy()
    end
end

-- ============================================================
-- 9. APLICACIONES DEL SISTEMA
-- ============================================================

-- APP: IMPRESORA AVANZADA
local function app_impresora()
    cls()
    header("IMPRESORA WORLDOS")
    
    if not peripheral.find("printer") then
        print("\n[] No se detectó ninguna impresora.")
        print("Por favor, conecte una impresora al ordenador.")
        play_sound("error")
        write_log("Intento de imprimir sin impresora", "ERROR")
        return wait()
    end
    
    print("\n")
    print("  Configuración del Documento        ")
    print("")
    
    io.write("\nTítulo del documento (Opcional): ")
    local titulo = read()
    
    print("\n--- Contenido ---")
    print("(Escribe línea por línea. Línea vacía para finalizar)")
    
    local lines = {}
    local count = 1
    while true do
        io.write(string.format("%02d  ", count))
        play_sound("typing")
        local s = read()
        if s == "" then break end
        table.insert(lines, s)
        count = count + 1
    end
    
    if #lines == 0 then
        print("\n[i] Documento vacío, operación cancelada.")
        return wait()
    end
    
    print("\n Imprimiendo documento...")
    local p = peripheral.find("printer")
    
    if p.newPage() then
        if titulo ~= "" then
            p.setCursorPos(1, 1)
            p.write(" " .. titulo .. " ")
        end
        
        local y = 2
        if titulo == "" then y = 1 end
        
        for _, v in ipairs(lines) do
            p.setCursorPos(1, y)
            p.write(v)
            y = y + 1
        end
        
        p.endPage()
        play_sound("success")
        print("\n[] Documento enviado a la bandeja de salida.")
        write_log("Documento impreso: " .. (titulo or "Sin título"), "PRINT")
    else
        print("\n[] La impresora no tiene papel o tinta.")
        play_sound("error")
        write_log("Error de impresión: Sin papel/tinta", "ERROR")
    end
    wait()
end

-- APP: AJUSTES DEL SISTEMA MEJORADOS
local function app_config()
    os.queueEvent("worldos_open_settings")
end

-- APP: WORLDCHAT (CHAT P2P)
local CHAT_NICK = os.getComputerLabel() or "User_" .. os.getComputerID()

local function app_chat()
    if not modem_present then
        cls()
        header("ERROR DE RED")
        print("\n[] No se detectó un módem en la parte trasera.")
        print("Este chat requiere conexión inalámbrica.")
        play_sound("error")
        write_log("Intento de chat sin módem", "ERROR")
        wait()
        return
    end
    
    while true do
        cls()
        term.setBackgroundColor(THEME.accent)
        term.setTextColor(THEME.accent_text)
        term.setCursorPos(1, 1)
        term.clearLine()
        print("  WORLDCHAT GLOBAL ")
        term.setBackgroundColor(THEME.bg)
        
        term.setCursorPos(1, 2)
        print("  Usuario: " .. CHAT_NICK)
        print("  Red: P2P Descentralizada")
        print(" Comandos: /nick [nombre], /salir")
        draw_rect(1, 5, 51, 1, colors.gray)
        
        local w, h = term.getSize()
        
        local function recibir()
            while true do
                local id, msg = rednet.receive("WORLD_CHAT")
                if msg and type(msg) == "table" and msg.nick and msg.text then
                    local color = colors.white
                    
                    if msg.nick == CHAT_NICK then
                        color = colors.gray
                    else
                        play_sound("chat")
                    end
                    
                    term.setTextColor(color)
                    print("[" .. msg.nick .. "]: " .. msg.text)
                    term.setTextColor(THEME.fg)
                end
            end
        end
        
        local function enviar()
            while true do
                term.setCursorPos(1, h)
                term.clearLine()
                term.setBackgroundColor(THEME.input)
                term.setTextColor(colors.white)
                io.write("  ")
                local t = read()
                term.setBackgroundColor(THEME.bg)
                term.setTextColor(THEME.fg)
                
                if t:sub(1, 5) == "/nick" then
                    local n = t:sub(7)
                    if n ~= "" then
                        CHAT_NICK = n
                        write_log("Nick cambiado a: " .. n, "CHAT")
                        return
                    end
                    
                elseif t == "/salir" then
                    write_log("Salida del chat", "CHAT")
                    error("EXIT_CHAT")
                    
                elseif t ~= "" then
                    rednet.broadcast({nick = CHAT_NICK, text = t}, "WORLD_CHAT")
                    
                    term.setTextColor(colors.lightGray)
                    local cx, cy = term.getCursorPos()
                    term.setCursorPos(1, cy - 1)
                    print("[Tú]: " .. t)
                    term.setTextColor(THEME.fg)
                    write_log("Mensaje enviado: " .. t, "CHAT")
                end
            end
        end
        
        local ok, err = pcall(function()
            parallel.waitForAny(recibir, enviar)
        end)
        
        if not ok and err == "EXIT_CHAT" then return end
    end
end

-- APP: WORLDGUARD ANTIVIRUS
local function app_antivirus()
    cls()
    header("WORLDGUARD ANTIVIRUS")
    print("")
    print("  Motor de Análisis Heurístico v2.0")
    print("")
    print("  Iniciando escaneo profundo de /apps...")
    print("")
    
    local apps = fs.list("/apps")
    if #apps == 0 then
        print("[i] No hay aplicaciones instaladas para analizar.")
        write_log("Escaneo antivirus: Sin apps", "SECURITY")
        wait()
        return
    end
    
    local amenazas = 0
    local limpio = 0
    
    for _, filename in ipairs(apps) do
        term.setTextColor(colors.yellow)
        write(" Escaneando: " .. filename .. " ")
        
        for i = 1, 3 do
            write(".")
            sleep(0.1)
        end
        
        play_sound("scan")
        
        local path = "/apps/" .. filename
        if fs.exists(path) and not fs.isDir(path) then
            local file = fs.open(path, "r")
            local content = file.readAll()
            file.close()
            
            local issues = {}
            if content:find("fs.delete") then
                table.insert(issues, "Borrado de archivos")
            end
            if content:find("os.shutdown") then
                table.insert(issues, "Apagado forzoso")
            end
            if content:find("os.reboot") then
                table.insert(issues, "Reinicio forzoso")
            end
            if content:find("http.post") then
                table.insert(issues, "Conexión externa")
            end
            if content:find("while true do end") then
                table.insert(issues, "Posible bucle infinito")
            end
            
            if #issues == 0 then
                term.setTextColor(colors.green)
                print("  SEGURO")
                limpio = limpio + 1
            else
                term.setTextColor(colors.red)
                print("  AMENAZA DETECTADA")
                term.setTextColor(colors.gray)
                print("     " .. table.concat(issues, ", "))
                amenazas = amenazas + 1
                write_log("Amenaza detectada en: " .. filename, "SECURITY")
            end
        else
            print("  OMITIDO")
        end
        term.setTextColor(THEME.fg)
    end
    
    print("\n" .. string.rep("=", 45))
    print("RESUMEN DEL ESCANEO:")
    print(string.rep("=", 45))
    print("Total de archivos: " .. #apps)
    term.setTextColor(colors.green)
    print("Archivos limpios: " .. limpio)
    term.setTextColor(colors.red)
    print("Amenazas detectadas: " .. amenazas)
    term.setTextColor(THEME.fg)
    print(string.rep("", 45))
    
    if amenazas == 0 then
        term.setTextColor(THEME.success)
        print("\n EL SISTEMA ESTÁ COMPLETAMENTE SEGURO")
        play_sound("success")
    else
        term.setTextColor(THEME.error)
        print("\n SE ENCONTRARON " .. amenazas .. " POSIBLES AMENAZAS")
        print("Se recomienda revisar los archivos marcados.")
        play_sound("warning")
    end
    
    term.setTextColor(THEME.fg)
    write_log("Escaneo completado: " .. amenazas .. " amenazas", "SECURITY")
    wait()
end

-- APP: WORLD AI
local function app_worldai()
    if not is_ai_allowed() then
        feature_blocked_screen("WORLD AI", "Tu dispositivo no tiene los recursos suficientes para abrir este archivo")
        return
    end
    if not modem_present then
        cls()
        header("WORLD AI")
        print("\n[] Se requiere modem para usar la IA.")
        play_sound("error")
        wait()
        return
    end

    local server_id = ensure_ai_server()
    if not server_id then
        cls()
        header("WORLD AI")
        print("\n[] No se encontró un servidor AI disponible.")
        wait()
        return
    end

    local memory = {
        { role = "system", content = "Eres una IA útil dentro de Minecraft CC:Tweaked. Te llamas WorldAI y tu desarrollador es WorldCorp." }
    }

    local function ask_ai(prompt)
        if capability.mode == "media" then
            local credits = load_ai_credits() or 0
            if credits <= 0 then
                return "Créditos de IA agotados."
            end
            local cost = math.max(1, math.ceil(#tostring(prompt) / 200))
            if credits - cost < 0 then
                return "Créditos insuficientes para esta solicitud."
            end
            save_ai_credits(credits - cost)
        end
        table.insert(memory, {role = "user", content = prompt})
        local hw = load_hardware_config()
        rednet.send(server_id, {action = "ASK", messages = memory, hw = hw}, "WORLDOS_AI")
        local timer = os.startTimer(6)
        while true do
            local ev = {os.pullEvent()}
            if ev[1] == "timer" and ev[2] == timer then
                return "Tiempo de espera agotado."
            elseif ev[1] == "rednet_message" and ev[4] == "WORLDOS_AI" then
                local msg = ev[3]
                if type(msg) == "table" then
                    if msg.reply then
                        table.insert(memory, {role = "assistant", content = msg.reply})
                        if #memory > 10 then table.remove(memory, 2) end
                        return msg.reply
                    elseif msg.error then
                        return "Error: " .. msg.error
                    end
                end
            end
        end
    end

    while true do
        cls()
        header("WORLD AI")
        print("Servidor AI: " .. tostring(server_id))
        print("")
        local credits = load_ai_credits()
        if capability.mode == "media" then
            print("Créditos IA: " .. tostring(credits or 0))
            print("")
        end
        print("1) Chat con IA")
        print("2) Crear app con IA")
        print("3) Crear web con IA")
        print("4) Deploy app")
        print("5) Deploy web")
        print("6) Volver")
        io.write("\n Opción: ")
        local op = read_with_home()

        if op == "1" then
            cls()
            header("WORLD AI CHAT")
            print("Escribe 'exit' para salir.")
            while true do
                io.write("\nTú: ")
                local input = read_with_home()
                if input == "exit" then break end
                local reply = ask_ai(input)
                print("\nIA: " .. reply)
            end
        elseif op == "2" then
            cls()
            header("WORLD AI APP")
            io.write("\nDescribe la app: ")
            local prompt = read_with_home()
            io.write("Nombre de la app: ")
            local name = read_with_home()
            local reply = ask_ai("Genera una app estilo v0.dev para CC:Tweaked. Responde solo con el codigo.\n" .. prompt)
            print("\nIA:\n" .. reply)
            if name ~= "" and reply and not reply:find("Créditos") then
                rednet.send(server_id, {action = "DEPLOY_APP", name = name, content = reply, hw = load_hardware_config()}, "WORLDOS_AI")
                print("\n[] App enviada para publicar.")
            end
            wait()
        elseif op == "3" then
            cls()
            header("WORLD AI WEB")
            io.write("\nDescribe la web: ")
            local prompt = read_with_home()
            io.write("Dominio de la web (ENTER para usar tu ID): ")
            local name = read_with_home()
            if name == "" then
                name = tostring(os.getComputerID())
            end
            local reply = ask_ai("Genera una web estilo v0.dev usando SOLO el lenguaje WorldWeb (text./button.) y SIN Lua. Usa lineas como:\ntext.text:(\"Titulo\")\ntext.text:(\"Descripcion\").color:(\"lightBlue\")\nbutton.text:(\"Abrir\").link:(\"/inicio\")\nbutton.text:(\"Instalar\").runcommand:(\"pastebin get XXXX startup\")\nDevuelve solo las lineas del lenguaje WorldWeb.\n" .. prompt)
            print("\nIA:\n" .. reply)
            if reply and not reply:find("Créditos") then
                rednet.send(server_id, {action = "DEPLOY_WEB", name = name, content = reply, hw = load_hardware_config()}, "WORLDOS_AI")
                print("\n[] Web enviada para publicar.")
            end
            wait()
        elseif op == "4" then
            cls()
            header("DEPLOY APP")
            io.write("\nNombre de la app: ")
            local name = read_with_home()
            io.write("Contenido: ")
            local content = read_with_home()
            rednet.send(server_id, {action = "DEPLOY_APP", name = name, content = content, hw = load_hardware_config()}, "WORLDOS_AI")
            print("\n[] Solicitud enviada.")
            wait()
        elseif op == "5" then
            cls()
            header("DEPLOY WEB")
            io.write("\nDominio de la web: ")
            local name = read_with_home()
            io.write("Contenido: ")
            local content = read_with_home()
            if name == "" then
                name = tostring(os.getComputerID())
            end
            rednet.send(server_id, {action = "DEPLOY_WEB", name = name, content = content, hw = load_hardware_config()}, "WORLDOS_AI")
            print("\n[] Solicitud enviada.")
            wait()
        elseif op == "6" then
            return
        end
    end
end

-- APP: BANCO WORLDPAY
local function app_banco()
    local function ensure_bank_access()
        local pin = get_bank_pin()
        if not pin then
            cls()
            header("CONFIGURAR PIN")
            print("\nCrea un PIN para tu cuenta WorldPay.")
            io.write("PIN (4-6 dígitos): ")
            local p1 = read_with_home()
            io.write("Repite PIN: ")
            local p2 = read_with_home()
            if p1 ~= "" and p1 == p2 then
                set_bank_pin(p1)
                print("\n[] PIN configurado.")
                sleep(1)
                return true
            end
            print("\n[] PIN no válido.")
            wait()
            return false
        end

        for attempt = 1, 3 do
            cls()
            header("ACCESO WORLDpay")
            io.write("\nPIN: ")
            local entered = read_with_home()
            if entered == pin then
                return true
            end
            print("\n[] PIN incorrecto.")
            sleep(1)
        end
        return false
    end

    local function manage_remote_access()
        cls()
        header("ACCESO REMOTO WORLDPAY")

        print("")
        print("Estado: ACTIVADO")
        print("")
        print("1) Ver instrucciones de acceso")
        print("2) Volver")
        io.write("\nOpción: ")
        local op = read_with_home()

        if op == "1" then
            cls()
            header("INSTRUCCIONES")
            print("")
            print("Para acceder desde otro ordenador:")
            print("1) Acceso remoto siempre está activado.")
            print("2) Comparte tu ID de cuenta y tu PIN.")
            print("")
            print("ID de cuenta: " .. os.getComputerID())
            print("PIN: (el que configuraste en WorldPay)")
            print("")
            print("Nota: el equipo debe estar encendido y con módem.")
            wait()
        end
    end

    local function remote_account_session()
        if not modem_present then
            print("\n[] Se requiere módem para acceso remoto.")
            play_sound("error")
            wait()
            return
        end

        cls()
        header("ACCESO A OTRA CUENTA")
        io.write("\nID de la cuenta: ")
        local target_id = tonumber(read_with_home())
        io.write("PIN de la cuenta: ")
        local pin = normalize_pin(read_with_home())

        if not target_id or pin == "" then
            print("\n[] Datos inválidos.")
            wait()
            return
        end

        local function send_request(action, payload)
            local request = payload or {}
            request.action = action
            request.pin = pin
            rednet.send(target_id, request, "WORLDOS_WORLDPAY")
            local sender, response, protocol = rednet.receive("WORLDOS_WORLDPAY", 4)
            if sender ~= target_id or protocol ~= "WORLDOS_WORLDPAY" or type(response) ~= "table" then
                return {ok = false, error = "Sin respuesta del servidor"}
            end
            return response
        end

        local auth = send_request("PING", {})
        if not auth.ok then
            print("\n[] No se pudo contactar con la cuenta.")
            wait()
            return
        end

        while true do
            cls()
            header("CUENTA REMOTA #" .. target_id)
            print("")
            print("1) Ver saldo")
            print("2) Enviar dinero")
            print("3) Ver ID de cuenta")
            print("4) Salir")
            io.write("\nOpción: ")
            local op = read_with_home()

            if op == "1" then
                local resp = send_request("BALANCE", {})
                if resp.ok then
                    print("\nSaldo remoto: $ " .. resp.balance)
                else
                    print("\n[] " .. (resp.error or "Error"))
                end
                wait()
            elseif op == "2" then
                io.write("\nID destinatario: ")
                local dest = tonumber(read_with_home())
                io.write("Cantidad: $")
                local amount = tonumber(read_with_home())
                local resp = send_request("TRANSFER", {dest = dest, amount = amount})
                if resp.ok then
                    print("\n[] Transferencia enviada.")
                    print("Nuevo saldo: $ " .. resp.balance)
                else
                    print("\n[] " .. (resp.error or "Error"))
                end
                wait()
            elseif op == "3" then
                local resp = send_request("ACCOUNT", {})
                if resp.ok then
                    print("\nCuenta remota: ID#" .. resp.account)
                    if resp.label and resp.label ~= "" then
                        print("Etiqueta: " .. resp.label)
                    end
                else
                    print("\n[] " .. (resp.error or "Error"))
                end
                wait()
            elseif op == "4" then
                return
            end
        end
    end

    if not ensure_bank_access() then
        return
    end

    while true do
        cls()
        header("WORLDPAY BANKING")
        
        local saldo = getSaldo()
        
        print("")
        print("         TU CUENTA WORLDPAY           ")
        print("")
        term.setTextColor(colors.yellow)
        print("  Saldo: $ " .. saldo)
        term.setTextColor(THEME.fg)
        print("  ID Cuenta: " .. os.getComputerID())
        print("")
        print("")
        
        print(" OPERACIONES")
        print(" 1)  Enviar dinero (WorldPay)")
        print(" 2)  Ver mi ID de cuenta")
        print(" 3)  Canjear Tarjeta Regalo")
        print(" 4)  Historial de transacciones")
        print(" 5)  Cambiar PIN")
        print(" 6)  Acceso remoto a mi cuenta")
        print(" 7)  Acceder a otra cuenta")
        print(" 8)   Volver al menú")
        
        io.write("\n Opción: ")
        local op = read()
        play_sound("click")
        
        if op == "1" then
            if not modem_present then
                print("\n[] Se requiere módem para transferencias.")
                play_sound("error")
                wait()
            else
                cls()
                header("TRANSFERENCIA WORLDPAY")
                
                print("\n")
                print("  Envío de Fondos P2P             ")
                print("")
                
                io.write("\nID del Destinatario: ")
                local dest = tonumber(read())
                
                io.write("Cantidad a enviar: $")
                local cant = tonumber(read())
                
                if dest and cant and cant > 0 then
                    if subSaldo(cant) then
                        print("\n Procesando transferencia...")
                        sleep(0.5)
                        rednet.send(dest, {monto = cant}, "WORLDOS_BIZUM")
                        sleep(0.5)
                        
                        print("[] Transferencia completada exitosamente")
                        print("\n Detalles:")
                        print("   Destinatario: ID#" .. dest)
                        print("   Monto: $" .. cant)
                        print("   Nuevo saldo: $" .. getSaldo())
                        
                        play_sound("cash")
                        write_log("Transferencia enviada: $" .. cant .. " a ID " .. dest, "TRANSACTION")
                    else
                        print("\n[] Saldo insuficiente para esta operación.")
                        print("Saldo actual: $" .. getSaldo())
                        print("Monto solicitado: $" .. cant)
                        play_sound("error")
                    end
                else
                    print("\n[] Datos inválidos. Verifica la información.")
                    play_sound("error")
                end
                wait()
            end
            
        elseif op == "2" then
            cls()
            header("INFORMACIÓN DE CUENTA")
            
            print("\n")
            print("  DATOS PARA RECIBIR TRANSFERENCIAS   ")
            print("")
            print("                                        ")
            term.setTextColor(colors.cyan)
            print("  TU ID DE WORLDPAY:")
            print("  " .. string.rep(" ", 15) .. os.getComputerID())
            term.setTextColor(THEME.fg)
            print("                                        ")
            print("")
            
            print("\n INFORMACIÓN:")
            print("   • Comparte este ID para recibir pagos")
            print("   • Las transferencias son instantáneas")
            print("   • Recibirás notificaciones automáticas")
            print("   • No se requieren comisiones")
            
            wait()
            
        elseif op == "3" then
            cls()
            header("CANJEAR TARJETA REGALO")
            
            print("\n Sistema de Canje WorldCard")
            print("\n1. Inserta el disquete con la tarjeta")
            print("2. Presiona ENTER para continuar")
            read()
            
            local drive = peripheral.find("drive")
            if drive and drive.isDiskPresent() then
                local card_path = drive.getMountPath() .. "/worldcard.data"
                
                if fs.exists(card_path) then
                    local h = fs.open(card_path, "r")
                    local valor = tonumber(h.readAll())
                    h.close()
                    
                    if valor and valor > 0 then
                        addSaldo(valor)
                        fs.delete(card_path)
                        drive.setDiskLabel("WorldCard Usada")
                        
                        print("\n[] ¡Tarjeta válida!")
                        print("\n Se han acreditado $" .. valor)
                        print(" Nuevo saldo: $" .. getSaldo())
                        
                        play_sound("cash")
                        write_log("Tarjeta canjeada: $" .. valor, "TRANSACTION")
                    else
                        print("\n[] Tarjeta inválida o ya utilizada.")
                        play_sound("error")
                    end
                else
                    print("\n[] El disco no contiene una WorldCard válida.")
                    play_sound("error")
                end
            else
                print("\n[] No se detectó ningún disco.")
                play_sound("error")
            end
            wait()
            
        elseif op == "4" then
            cls()
            header("HISTORIAL DE TRANSACCIONES")
            
            print("\nConsultando registro de operaciones...")
            sleep(0.5)
            
            if fs.exists("/world_data/logs/system.log") then
                local h = fs.open("/world_data/logs/system.log", "r")
                local transactions = {}
                local line = h.readLine()
                
                while line do
                    if line:find("TRANSACTION") then
                        table.insert(transactions, line)
                    end
                    line = h.readLine()
                end
                h.close()
                
                if #transactions > 0 then
                    print("\nÚltimas " .. math.min(10, #transactions) .. " transacciones:")
                    print(string.rep("-", 45))
                    
                    local start = math.max(1, #transactions - 9)
                    for i = start, #transactions do
                        print(transactions[i])
                    end
                else
                    print("\n[i] No hay transacciones registradas.")
                end
            else
                print("\n[i] No hay historial disponible.")
            end
            wait()
            
        elseif op == "5" then
            cls()
            header("CAMBIAR PIN")
            io.write("\nPIN actual: ")
            local current = read_with_home()
            if normalize_pin(current) ~= get_bank_pin() then
                print("\n[] PIN incorrecto.")
                wait()
            else
                io.write("Nuevo PIN: ")
                local p1 = read_with_home()
                io.write("Repite PIN: ")
                local p2 = read_with_home()
                if normalize_pin(p1) ~= "" and normalize_pin(p1) == normalize_pin(p2) then
                    set_bank_pin(p1)
                    print("\n[] PIN actualizado.")
                    sleep(1)
                else
                    print("\n[] PIN no válido.")
                    wait()
                end
            end
        elseif op == "6" then
            manage_remote_access()
        elseif op == "7" then
            remote_account_session()
        elseif op == "8" then
            return
        else
            play_sound("error")
        end
    end
end

-- APP: NAVEGADOR WEB WORLDWEB
local function web_unquote(value)
    if not value then return "" end
    local trimmed = value:gsub("^%s+", ""):gsub("%s+$", "")
    local first = trimmed:sub(1, 1)
    local last = trimmed:sub(-1)
    if (first == "\"" and last == "\"") or (first == "'" and last == "'") then
        return trimmed:sub(2, -2)
    end
    return trimmed
end

local function web_parse_color(name)
    if not name or name == "" then return nil end
    local key = string.lower(name)
    return colors[key]
end

local function web_wrap_text(text, width)
    if textutils and textutils.wrap then
        return textutils.wrap(text, width)
    end
    local lines = {}
    local current = ""
    for word in text:gmatch("%S+") do
        if #current + #word + 1 > width then
            table.insert(lines, current)
            current = word
        else
            if current == "" then
                current = word
            else
                current = current .. " " .. word
            end
        end
    end
    if current ~= "" then
        table.insert(lines, current)
    end
    if #lines == 0 then
        table.insert(lines, "")
    end
    return lines
end

local function web_parse_content(content)
    local elements = {}
    if not content or content == "" then
        return elements
    end

    for line in content:gmatch("[^\r\n]+") do
        local trimmed = line:gsub("^%s+", ""):gsub("%s+$", "")
        local kind = trimmed:match("^(%w+)%s*%.")

        if kind == "text" or kind == "button" or kind == "subpage" then
            local attrs = {}
            local rest = trimmed:sub(#kind + 2)
            for key, value in rest:gmatch("([%w_]+)%s*:%((.-)%)") do
                attrs[string.lower(key)] = web_unquote(value)
            end

            if kind == "text" and attrs.text then
                table.insert(elements, {
                    type = "text",
                    text = attrs.text,
                    color = web_parse_color(attrs.color),
                    bg = web_parse_color(attrs.bg)
                })
            elseif kind == "button" and attrs.text then
                table.insert(elements, {
                    type = "button",
                    text = attrs.text,
                    link = attrs.link,
                    runcommand = attrs.runcommand,
                    color = web_parse_color(attrs.color),
                    bg = web_parse_color(attrs.bg)
                })
            elseif kind == "subpage" and attrs.link then
                table.insert(elements, {
                    type = "subpage",
                    link = attrs.link
                })
            else
                table.insert(elements, {type = "raw", text = line})
            end
        else
            table.insert(elements, {type = "raw", text = line})
        end
    end

    return elements
end

local function web_run_command_line(command_line)
    if not command_line or command_line == "" then return end
    local hw = load_hardware_config()
    local cpu = hw.cpu or "media"
    if cpu == "baja" or cpu == "low" then
        sleep(1.2)
    elseif cpu == "media" or cpu == "medium" then
        sleep(0.4)
    else
        sleep(0.1)
    end
    if shell and shell.parse then
        local args = {shell.parse(command_line)}
        shell.run(table.unpack(args))
    else
        local args = {}
        for word in command_line:gmatch("%S+") do
            table.insert(args, word)
        end
        shell.run(table.unpack(args))
    end
end

local function app_web_browser()
    local allowed, reason = is_feature_allowed("web_browser")
    if not allowed then
        feature_blocked_screen("WORLDWEB BROWSER", reason)
        return
    end

    cls()
    header("WORLDWEB BROWSER")
    
    if not modem_present then
        print("\n[] Se requiere conexión a internet (Módem).")
        play_sound("error")
        write_log("Intento de navegación sin módem", "ERROR")
        wait()
        return
    end
    
    print("\n")
    print("  Navegador Web Descentralizado        ")
    print("")
    
    print("\nIntroduce la dirección web (ID del Servidor):")
    io.write(" world://")
    local target = read()

    local function resolve_domain(domain)
        rednet.broadcast({action = "RESOLVE", domain = domain}, "WORLD_WEB_DNS")
        local timer = os.startTimer(2)
        while true do
            local ev = {os.pullEvent()}
            if ev[1] == "rednet_message" and ev[4] == "WORLD_WEB_DNS" then
                local msg = ev[3]
                if type(msg) == "table" and msg.domain == domain and msg.id then
                    return msg.id
                end
            elseif ev[1] == "timer" and ev[2] == timer then
                return nil
            end
        end
    end

    local requested_label = target
    local id = tonumber(target)
    if not id and target ~= "" then
        id = resolve_domain(target)
        if not id then
            print("\n[] Dominio no encontrado.")
            play_sound("error")
            wait()
            return
        end
    elseif id then
        requested_label = tostring(id)
    end

    local function fetch_page(target_id, subpage)
        if subpage then
            print("\n Conectando a world://" .. requested_label .. subpage .. " ...")
        else
            print("\n Conectando a world://" .. requested_label .. " ...")
        end
        play_sound("click")

        rednet.send(target_id, {action = "GET_INDEX", subpage = subpage}, "WORLD_WEB")

        local rid, msg = rednet.receive("WORLD_WEB", 5)
        if rid and msg then
            play_sound("success")
            write_log("Navegación exitosa a world://" .. requested_label, "WEB")
            return msg
        end
        return nil
    end

    local function render_page(target_id, content, subpage)
        local w, h = term.getSize()
        local content_width = w - 2
        local max_rows = math.max(1, h - 4)

        local elements = web_parse_content(content)
        local subpages = {}
        local actions = {}
        local lines = {}

        local function push_line(text, fg, bg, action)
            table.insert(lines, {text = text, fg = fg, bg = bg, action = action})
        end

        for _, element in ipairs(elements) do
            if element.type == "text" then
                local wrapped = web_wrap_text(element.text, content_width)
                for _, segment in ipairs(wrapped) do
                    push_line(segment, element.color, element.bg, nil)
                end
            elseif element.type == "button" then
                local index = #actions + 1
                table.insert(actions, element)
                local label = "[" .. index .. "] " .. element.text
                local wrapped = web_wrap_text(label, content_width)
                for _, segment in ipairs(wrapped) do
                    push_line(segment, element.color or colors.blue, element.bg, element)
                end
            elseif element.type == "subpage" then
                if element.link then
                    subpages[element.link] = true
                end
            elseif element.type == "raw" then
                local wrapped = web_wrap_text(element.text, content_width)
                for _, segment in ipairs(wrapped) do
                    push_line(segment, colors.black, colors.white, nil)
                end
            end
        end

        local function resolve_action(action)
            if action.link and action.link ~= "" then
                if action.link:sub(1, 1) == "/" then
                    if not subpages[action.link] then
                        cls()
                        header("WORLDWEB")
                        print("\n[] Subpágina no encontrada.")
                        wait()
                        return {type = "refresh"}
                    end
                    return {type = "subpage", path = action.link}
                end
                local link_id = tonumber(action.link)
                if link_id then
                    return {type = "link", id = link_id}
                end
                cls()
                header("WORLDWEB")
                print("\n[] ID de enlace inválido.")
                wait()
                return {type = "refresh"}
            end
            if action.runcommand and action.runcommand ~= "" then
                cls()
                header("WORLDWEB COMMAND")
                print("\nEjecutando comando...")
                web_run_command_line(action.runcommand)
                print("\nComando finalizado. Presiona ENTER para volver.")
                read()
                return {type = "refresh"}
            end
            return nil
        end

        local offset = 0

        local function render_frame()
            cls(colors.white, colors.black)
            term.setBackgroundColor(colors.lightGray)
            term.setTextColor(colors.black)
            term.setCursorPos(1, 1)
            term.clearLine()
            local label = subpage and ("world://" .. requested_label .. subpage) or ("world://" .. requested_label)
            term.write("  WorldWeb | Sitio: " .. label)
            term.setCursorPos(w - 4, 1)
            term.write("[X]")
            term.setBackgroundColor(colors.gray)
            term.setCursorPos(1, 2)
            term.write(string.rep(" ", w))

            for i = 1, max_rows do
                local idx = offset + i
                local line = lines[idx]
                term.setCursorPos(2, i + 2)
                term.clearLine()
                if line then
                    term.setBackgroundColor(line.bg or colors.white)
                    term.setTextColor(line.fg or colors.black)
                    term.setCursorPos(2, i + 2)
                    term.write(line.text)
                end
            end

            term.setCursorPos(1, h - 1)
            term.setBackgroundColor(colors.lightGray)
            term.setTextColor(colors.gray)
            term.clearLine()
            if #actions > 0 then
                term.write(" Clic, número + ENTER, o flechas para scroll")
            else
                term.write(" Flechas para scroll, ENTER para salir")
            end
            term.setBackgroundColor(colors.white)
            term.setTextColor(colors.black)
            term.setCursorPos(2, h)
            term.clearLine()
            term.write(" Opción: ")
        end

        render_frame()

        local input = ""
        while true do
            local ev = {os.pullEvent()}
            if ev[1] == "char" then
                input = input .. ev[2]
                term.setCursorPos(2, h)
                term.clearLine()
                term.write(" Opción: " .. input)
            elseif ev[1] == "key" then
                if ev[2] == keys.enter then
                    if input == "" then
                        return nil
                    end
                    local choice = tonumber(input)
                    local action = choice and actions[choice] or nil
                    if not action then
                        return nil
                    end
                    return resolve_action(action)
                elseif ev[2] == keys.backspace then
                    if #input > 0 then
                        input = input:sub(1, -2)
                        term.setCursorPos(2, h)
                        term.clearLine()
                        term.write(" Opción: " .. input)
                    end
                elseif ev[2] == keys.down then
                    if offset + max_rows < #lines then
                        offset = offset + 1
                        render_frame()
                    end
                elseif ev[2] == keys.up then
                    if offset > 0 then
                        offset = offset - 1
                        render_frame()
                    end
                end
            elseif ev[1] == "mouse_click" then
                local mx, my = ev[3], ev[4]
                if my >= 3 and my <= (max_rows + 2) and mx >= 2 and mx <= w - 1 then
                    local idx = offset + (my - 2)
                    local line = lines[idx]
                    if line and line.action then
                        return resolve_action(line.action)
                    end
                end
            end
        end
    end

    if not id then
        print("\n[] ID de servidor inválido.")
        play_sound("error")
        wait()
        return
    end

    local current_id = id
    local current_subpage = nil
    while current_id do
        local page = fetch_page(current_id, current_subpage)
        if not page then
            print("\n[] Tiempo de espera agotado.")
            print("El servidor no responde o no existe.")
            play_sound("error")
            write_log("Error de navegación: Timeout", "ERROR")
            wait()
            return
        end
        local result = render_page(current_id, page, current_subpage)
        if not result then
            return
        end
        if result.type == "link" then
            current_id = result.id
            current_subpage = nil
            requested_label = tostring(current_id)
        elseif result.type == "subpage" then
            current_subpage = result.path
        elseif result.type == "refresh" then
            current_id = current_id
        else
            return
        end
    end
end

-- APP: SERVIDOR WEB HOSTING
local function web_host_panel()
    animate_panel_open("Panel WorldWeb")
    while true do
        cls(colors.blue, colors.white)
        draw_centered_text(6, "", colors.blue, colors.white)
        draw_centered_text(7, "    SERVIDOR ONLINE", colors.blue, colors.lime)
        draw_centered_text(8, "", colors.blue, colors.white)

        local domain = ""
        if fs.exists("/www/domain.txt") then
            local h = fs.open("/www/domain.txt", "r")
            domain = h.readAll()
            h.close()
        end
        local domain_label = domain ~= "" and ("world://" .. domain) or "(sin dominio)"
        draw_centered_text(10, "URL: world://" .. os.getComputerID(), colors.blue, colors.yellow)
        draw_centered_text(11, "Dominio: " .. domain_label, colors.blue, colors.white)
        draw_centered_text(12, "Peticiones: " .. tostring(HOST_STATE.web_requests), colors.blue, colors.white)
        draw_centered_text(14, "M para minimizar | Hosting permanente", colors.blue, colors.lightGray)

        local ev, key = os.pullEvent("key")
        if key == keys.m then
            return
        end
    end
end

local function app_web_server()
    local allowed, reason = is_feature_allowed("web_host")
    if not allowed then
        feature_blocked_screen("WORLDWEB HOSTING", reason)
        return
    end

    local WEB_PATH = "/www/index.txt"
    if not fs.exists("/www") then fs.makeDir("/www") end

    local function read_page()
        if not fs.exists(WEB_PATH) then return nil end
        local h = fs.open(WEB_PATH, "r")
        local content = h.readAll()
        h.close()
        return content
    end

    local function extract_metadata(content)
        local title = "world://" .. os.getComputerID()
        local keywords = {}

        if content and content ~= "" then
            for line in content:gmatch("[^\r\n]+") do
                if line:match("%S") then
                    title = string.sub(line, 1, 80)
                    break
                end
            end

            local counts = {}
            for word in content:gmatch("%w+") do
                local k = string.lower(word)
                if #k >= 4 then
                    counts[k] = (counts[k] or 0) + 1
                end
            end

            local freq = {}
            for k, v in pairs(counts) do
                table.insert(freq, {word = k, count = v})
            end

            table.sort(freq, function(a, b)
                if a.count == b.count then return a.word < b.word end
                return a.count > b.count
            end)

            for i = 1, math.min(8, #freq) do
                table.insert(keywords, freq[i].word)
            end
        end

        return title, keywords
    end

    local function read_domain()
        if fs.exists("/www/domain.txt") then
            local h = fs.open("/www/domain.txt", "r")
            local domain = h.readAll()
            h.close()
            return domain
        end
        return ""
    end

    local function check_domain_available(domain)
        rednet.broadcast({action = "CHECK", domain = domain}, "WORLD_WEB_DNS")
        local timer = os.startTimer(2)
        while true do
            local ev = {os.pullEvent()}
            if ev[1] == "rednet_message" and ev[4] == "WORLD_WEB_DNS" then
                local msg = ev[3]
                if type(msg) == "table" and msg.domain == domain then
                    return false
                end
            elseif ev[1] == "timer" and ev[2] == timer then
                return true
            end
        end
    end
    
    while true do
        cls()
        header("WORLDWEB HOSTING")
        
        print("")
        print("  Panel de Control del Servidor       ")
        print("")
        local domain = read_domain()
        local domain_label = domain ~= "" and ("world://" .. domain) or "(sin dominio)"
        print("  Tu URL: world://" .. os.getComputerID())
        print("  Dominio: " .. domain_label)
        print("  Estado: DETENIDO")
        print("")
        print("")
        
        print(" ADMINISTRACIÓN")
        print(" 1)  Editar contenido (index.html)")
        print(" 2)  Configurar dominio")
        print(" 3)  INICIAR SERVIDOR")
        print(" 4)  Estadísticas de acceso")
        print(" 5)  Guía de lenguaje WorldWeb")
        print(" 6)   Volver")
        
        io.write("\n Opción: ")
        local op = read()
        play_sound("click")
        
        if op == "1" then
            shell.run("edit", WEB_PATH)
            write_log("Página web editada", "WEB")
            
        elseif op == "2" then
            cls()
            header("CONFIGURAR DOMINIO")
            print("\nEjemplo: midominio")
            io.write("\nNuevo dominio: ")
            local new_domain = read()
            if new_domain ~= "" then
                print("\nVerificando dominio...")
                local available = check_domain_available(new_domain)
                if available then
                    local h = fs.open("/www/domain.txt", "w")
                    h.write(new_domain)
                    h.close()
                    print("\n[] Dominio guardado: world://" .. new_domain)
                    write_log("Dominio asignado: " .. new_domain, "WEB")
                else
                    print("\n[] Dominio ya está en uso. Elige otro.")
                    play_sound("error")
                end
                wait()
            end
        elseif op == "3" then
            if not modem_present then
                print("\n[] Necesitas módem para hostear.")
                play_sound("error")
                wait()
            else
                HOST_STATE.web_enabled = true
                HOST_STATE.web_requests = 0
                save_hosting_state({web = true, appstore = HOST_STATE.appstore_enabled})
                write_log("Servidor web iniciado", "WEB")
                web_host_panel()
            end
            
        elseif op == "4" then
            cls()
            header("ESTADÍSTICAS DE ACCESO")
            
            print("\nConsultando logs de acceso web...")
            sleep(0.5)
            
            if fs.exists("/world_data/logs/system.log") then
                local h = fs.open("/world_data/logs/system.log", "r")
                local web_logs = {}
                local line = h.readLine()
                
                while line do
                    if line:find("WEB") and line:find("Petición") then
                        table.insert(web_logs, line)
                    end
                    line = h.readLine()
                end
                h.close()
                
                if #web_logs > 0 then
                    print("\n Total de peticiones: " .. #web_logs)
                    print("\nÚltimas 10 peticiones:")
                    print(string.rep("-", 45))
                    
                    local start = math.max(1, #web_logs - 9)
                    for i = start, #web_logs do
                        print(web_logs[i])
                    end
                else
                    print("\n[i] No hay peticiones registradas.")
                end
            else
                print("\n[i] No hay estadísticas disponibles.")
            end
            wait()
            
        elseif op == "5" then
            cls()
            header("GUÍA DE WORLDWEB")
            print("\nLenguaje simple para crear páginas avanzadas.")
            print("\nComandos básicos:")
            print(' text.text:("Texto")')
            print(' text.text:("Texto").color:("red")')
            print(' text.text:("Texto").bg:("lightGray")')
            print("")
            print("Botones de navegación:")
            print(' button.text:("Ir a tienda").link:("123")')
            print(' button.text:("Ir a subpagina").link:("/ayuda")')
            print("")
            print("Botones con comando:")
            print(' button.text:("Instalar").runcommand:("pastebin get XXXX startup")')
            print("")
            print("Subpaginas:")
            print(' subpage.link:("/ayuda")')
            print("")
            print("Notas:")
            print(" - Los colores aceptan nombres de ComputerCraft.")
            print(" - Puedes combinar color y fondo en cualquier línea.")
            wait()
        elseif op == "6" then
            return
        else
            play_sound("error")
        end
    end
end

-- APP: APPSTORE SERVER (PUBLICA UNA APP EN LA NUBE)
local APPSTORE_CFG = "/world_data/appstore_server.cfg"
local APPSTORE_APPS_CFG = "/world_data/appstore_apps.json"
local appstore_apps_cache = nil
local appstore_apps_cached_at = 0

load_appstore_apps = function()
    local current = now_ms()
    if appstore_apps_cache and current - appstore_apps_cached_at < CONFIG_CACHE_MS then
        return appstore_apps_cache
    end

    if not fs.exists(APPSTORE_APPS_CFG) then
        local cfg = load_appstore_cfg()
        appstore_apps_cache = {cfg}
        appstore_apps_cached_at = current
        return appstore_apps_cache
    end
    local h = fs.open(APPSTORE_APPS_CFG, "r")
    local data = textutils.unserializeJSON(h.readAll()) or {}
    h.close()
    appstore_apps_cache = data
    appstore_apps_cached_at = current
    return data
end

local function save_appstore_apps(apps)
    local h = fs.open(APPSTORE_APPS_CFG, "w")
    h.write(textutils.serializeJSON(apps))
    h.close()
    appstore_apps_cache = apps
    appstore_apps_cached_at = now_ms()
end

load_appstore_cfg = function()
    if not fs.exists(APPSTORE_CFG) then
        return {
            name = "Mi App",
            pastebin = "",
            description = "Aplicacion publicada",
            version = "1.0.0",
            price = 0,
            source_type = "pastebin",
            source_value = ""
        }
    end
    local h = fs.open(APPSTORE_CFG, "r")
    local lines = {}
    while true do
        local l = h.readLine()
        if not l then break end
        table.insert(lines, l)
    end
    h.close()
    return {
        name = lines[1] or "Mi App",
        pastebin = lines[2] or "",
        description = lines[3] or "Aplicacion publicada",
        version = lines[4] or "1.0.0",
        price = tonumber(lines[5]) or 0,
        source_type = lines[6] or "pastebin",
        source_value = lines[7] or ""
    }
end

local function save_appstore_cfg(cfg)
    local h = fs.open(APPSTORE_CFG, "w")
    h.writeLine(cfg.name or "Mi App")
    h.writeLine(cfg.pastebin or "")
    h.writeLine(cfg.description or "Aplicacion publicada")
    h.writeLine(cfg.version or "1.0.0")
    h.writeLine(tostring(cfg.price or 0))
    h.writeLine(cfg.source_type or "pastebin")
    h.writeLine(cfg.source_value or "")
    h.close()
end

local function appstore_host_panel()
    animate_panel_open("Panel AppStore")
    while true do
        cls(colors.blue, colors.white)
        draw_centered_text(5, "APPSTORE HOST ACTIVO", colors.blue, colors.white)
        draw_centered_text(7, "ID del servidor: " .. os.getComputerID(), colors.blue, colors.white)
        draw_centered_text(8, "Etiqueta: " .. (os.getComputerLabel() or "Sin etiqueta"), colors.blue, colors.white)
        draw_centered_text(10, "Peticiones: " .. tostring(HOST_STATE.appstore_requests), colors.blue, colors.white)
        draw_centered_text(12, "M para minimizar | Hosting permanente", colors.blue, colors.lightGray)

        local ev, key = os.pullEvent("key")
        if key == keys.m then
            return
        end
    end
end

local function appstore_fetch_list(timeout)
    local results = {}
    rednet.broadcast({action = "LIST"}, "WORLDOS_APPSTORE")
    local timer = os.startTimer(timeout or 3)
    while true do
        local ev = {os.pullEvent()}
        if ev[1] == "timer" and ev[2] == timer then
            break
        elseif ev[1] == "rednet_message" then
            local id, msg, protocol = ev[2], ev[3], ev[4]
            if protocol == "WORLDOS_APPSTORE" and type(msg) == "table" and msg.apps then
                for _, app in ipairs(msg.apps) do
                    table.insert(results, {
                        server = id,
                        label = msg.label,
                        name = app.name,
                        pastebin = app.pastebin,
                        description = app.description,
                        version = app.version,
                        price = app.price or 0,
                        source_type = app.source_type or "pastebin",
                        source_value = app.source_value or ""
                    })
                end
            end
        end
    end
    return results
end

appstore_check_updates = function()
    if not modem_present then return end
    local registry = load_apps_registry()
    if next(registry) == nil then return end
    local list = appstore_fetch_list(3)
    local updates = {}
    for _, entry in ipairs(list) do
        local local_app = registry[entry.name]
        if local_app and entry.version and compare_versions(local_app.version, entry.version) < 0 then
            table.insert(updates, entry.name .. " -> v" .. entry.version)
        end
    end
    if #updates > 0 then
        push_notification("Actualizaciones disponibles: " .. #updates, colors.orange, 4)
        write_log("Apps con actualización: " .. table.concat(updates, ", "), "UPDATE")
    end
end

local function app_appstore_server()
    local allowed, reason = is_feature_allowed("cloud_appstore")
    if not allowed then
        feature_blocked_screen("APPSTORE SERVER", reason)
        return
    end

    if not modem_present then
        cls()
        header("APPSTORE SERVER")
        print("\n[ERROR] Se requiere modem para publicar apps en la nube.")
        play_sound("error")
        wait()
        return
    end

    local cfg = load_appstore_cfg()

    while true do
        cls()
        header("APPSTORE SERVER")
        print("")
        print("Configuracion actual:")
        print(" Nombre: " .. cfg.name)
        print(" Pastebin ID: " .. (cfg.pastebin == "" and "(no definido)" or cfg.pastebin))
        print(" Descripcion: " .. cfg.description)
        print(" Version: " .. cfg.version)
        print(" Precio: $" .. tostring(cfg.price or 0))
        print(" Fuente: " .. (cfg.source_type or "pastebin"))
        print(" Valor fuente: " .. (cfg.source_value or ""))
        print("")
        print("1) Cambiar nombre")
        print("2) Cambiar Pastebin ID")
        print("3) Cambiar descripcion")
        print("4) Cambiar version")
        print("5) Cambiar precio")
        print("6) Cambiar fuente (archivo o Pastebin)")
        print("7) Guardar y comenzar a alojar")
        print("8) Volver")

        io.write("\nOpcion: ")
        local op = read_with_home()
        play_sound("click")

        if op == "1" then
            io.write("\nNuevo nombre: ")
            local n = read_with_home()
            if n ~= "" then cfg.name = n end
        elseif op == "2" then
            io.write("\nNuevo Pastebin ID: ")
            local p = read_with_home()
            if p ~= "" then cfg.pastebin = p end
        elseif op == "3" then
            io.write("\nNueva descripcion: ")
            local d = read_with_home()
            if d ~= "" then cfg.description = d end
        elseif op == "4" then
            io.write("\nNueva version: ")
            local v = read_with_home()
            if v ~= "" then cfg.version = v end
        elseif op == "5" then
            io.write("\nNuevo precio ($): ")
            local p = tonumber(read_with_home())
            if p and p >= 0 then cfg.price = p end
        elseif op == "6" then
            cls()
            header("FUENTE DE APP")
            print("\n1) Usar Pastebin")
            print("2) Usar archivo local")
            io.write("\nOpción: ")
            local source = read_with_home()
            if source == "1" then
                io.write("\nPastebin ID: ")
                local pid = read_with_home()
                if pid ~= "" then
                    cfg.source_type = "pastebin"
                    cfg.source_value = pid
                    cfg.pastebin = pid
                end
            elseif source == "2" then
                io.write("\nRuta del archivo: ")
                local path = read_with_home()
                if path ~= "" then
                    cfg.source_type = "file"
                    cfg.source_value = path
                end
            end
        elseif op == "7" then
            save_appstore_cfg(cfg)
            HOST_STATE.appstore_cfg = cfg
            HOST_STATE.appstore_requests = 0
            HOST_STATE.appstore_enabled = true
            save_hosting_state({web = HOST_STATE.web_enabled, appstore = true})
            local apps = load_appstore_apps()
            local exists = false
            for _, app in ipairs(apps) do
                if app.name == cfg.name then
                    app.pastebin = cfg.pastebin
                    app.description = cfg.description
                    app.version = cfg.version
                    app.price = cfg.price or 0
                    app.source_type = cfg.source_type or "pastebin"
                    app.source_value = cfg.source_value or ""
                    exists = true
                    break
                end
            end
            if not exists then
                table.insert(apps, {
                    name = cfg.name,
                    pastebin = cfg.pastebin,
                    description = cfg.description,
                    version = cfg.version,
                    price = cfg.price or 0,
                    source_type = cfg.source_type or "pastebin",
                    source_value = cfg.source_value or ""
                })
            end
            save_appstore_apps(apps)
            write_log("AppStore host iniciado", "WEB")
            appstore_host_panel()
            break
        elseif op == "8" then
            return
        end
    end
end

-- APP: APPSTORE CLIENTE (TIENDA DE APPS EN LA NUBE)
local function app_appstore_client()
    local allowed, reason = is_feature_allowed("cloud_appstore")
    if not allowed then
        feature_blocked_screen("CLOUD APPSTORE", reason)
        return
    end

    if not modem_present then
        cls()
        header("CLOUD APPSTORE")
        print("\n[ERROR] Se requiere modem para usar la tienda.")
        play_sound("error")
        wait()
        return
    end

    local function descargar_app(entry, is_update)
        local registry = load_apps_registry()
        local installed = registry[entry.name]

        if is_update and not installed then
            cls()
            header("ACTUALIZAR APP")
            print("\n[] Esta app no está instalada desde la tienda.")
            print("Descárgala primero para registrar la compra.")
            play_sound("error")
            wait()
            return
        end

        cls()
        header(is_update and "ACTUALIZAR APP" or "DESCARGAR APP")
        print("\nApp: " .. entry.name)
        print("Servidor: " .. entry.server .. " (" .. (entry.label or "sin etiqueta") .. ")")
        print("Version: " .. (entry.version or "desconocida"))
        print("Descripcion: " .. (entry.description or ""))
        if is_update then
            print("Versión instalada: " .. (installed.version or "desconocida"))
            print("Precio de actualización: $0")
        else
            print("Precio: $" .. tostring(entry.price or 0))
        end
        local dest = "/apps/" .. entry.name

        local function descargar_desde_archivo()
            rednet.send(entry.server, {action = "GET_FILE", name = entry.name}, "WORLDOS_APPSTORE")
            local timer = os.startTimer(3)
            while true do
                local ev = {os.pullEvent()}
                if ev[1] == "timer" and ev[2] == timer then
                    return false, "Tiempo de espera agotado."
                elseif ev[1] == "rednet_message" and ev[4] == "WORLDOS_APPSTORE" then
                    local msg = ev[3]
                    if type(msg) == "table" and msg.content then
                        fs.delete(dest)
                        local h = fs.open(dest, "w")
                        h.write(msg.content)
                        h.close()
                        return true
                    elseif type(msg) == "table" and msg.error then
                        return false, msg.error
                    end
                end
            end
        end

        if not is_update and entry.price and entry.price > 0 then
            if getSaldo() < entry.price then
                print("\n[] Saldo insuficiente para comprar esta app.")
                play_sound("error")
                wait()
                return
            end
            print("\nConfirmar compra por $" .. entry.price .. " (s/n)")
            io.write(" ")
            local confirm = string.lower(read())
            if confirm ~= "s" and confirm ~= "si" then
                print("\n[i] Operación cancelada.")
                wait()
                return
            end
            if subSaldo(entry.price) then
                rednet.send(entry.server, {monto = entry.price}, "WORLDOS_BIZUM")
                write_log("Pago enviado a servidor " .. entry.server .. " por $" .. entry.price, "TRANSACTION")
            else
                print("\n[] Saldo insuficiente.")
                play_sound("error")
                wait()
                return
            end
        end
        print("\nDestino: " .. dest)
        if is_update and fs.exists(dest) then
            print("Eliminando versión anterior...")
            fs.delete(dest)
        end
        local ok, err
        if entry.source_type == "file" then
            print("Descargando desde servidor...")
            ok, err = descargar_desde_archivo()
        else
            print("Descargando desde Pastebin ID: " .. entry.pastebin)
            local ran, result = pcall(function()
                fs.delete(dest)
                return shell.run("pastebin", "get", entry.pastebin, dest)
            end)
            ok = ran and result and fs.exists(dest)
            if not ran then
                err = result
            elseif not result then
                err = "Pastebin no pudo descargar el archivo."
            elseif not fs.exists(dest) then
                err = "La descarga terminó sin crear el archivo de la app."
            end
        end

        if ok then
            print(is_update and "\n[OK] App actualizada correctamente." or "\n[OK] App descargada en: " .. dest)
            play_sound("success")
            write_log(
                (is_update and "App actualizada desde tienda: " or "App descargada desde tienda: ") .. entry.name,
                is_update and "UPDATE" or "INSTALL"
            )
            registry[entry.name] = {
                version = entry.version or "",
                server = entry.server,
                price = entry.price or 0
            }
            save_apps_registry(registry)
        else
            print(is_update and "\n[ERROR] No se pudo actualizar la app." or "\n[ERROR] No se pudo descargar la app.")
            if err then print(err) end
            play_sound("error")
        end
        wait()
    end

    local function vista_listado(entries)
        local query = ""
        local page = 1

        local function filtrar(lista)
            if query == "" then return lista end
            local result = {}
            local q = string.lower(query)
            for _, app in ipairs(lista) do
                if string.find(string.lower(app.name or ""), q, 1, true) then
                    table.insert(result, app)
                end
            end
            return result
        end

        local function total_pages(lista, per_page)
            return math.max(1, math.ceil(#lista / per_page))
        end

        while true do
            local filtered = filtrar(entries)
            local registry = load_apps_registry()
            local w, h = term.getSize()
            local per_page = math.max(1, h - 14)
            local pages = total_pages(filtered, per_page)
            if page > pages then page = pages end

            cls()
            header("TIENDA CLOUD")
            print("\n----------------------------------------")
            if #filtered == 0 then
                print("No se encontraron apps publicadas.")
            else
                local start_idx = (page - 1) * per_page + 1
                local end_idx = math.min(#filtered, start_idx + per_page - 1)
                print(string.format("Apps disponibles (%d) - Pagina %d/%d\n", #filtered, page, pages))
                for i = start_idx, end_idx do
                    local app = filtered[i]
                    local line = string.format("%d) %s [ID %s] v%s $%s", i, app.name, tostring(app.server), app.version or "?", tostring(app.price or 0))
                    local installed = registry[app.name]
                    if installed then
                        if app.version and compare_versions(installed.version, app.version) < 0 then
                            line = line .. " [ACTUALIZACIÓN]"
                        else
                            line = line .. " [INSTALADA]"
                        end
                    end
                    print(line)
                    if app.description and app.description ~= "" then
                        print("    " .. app.description)
                    end
                end
            end
            print("\nOpciones:")
            print("  r) Refrescar lista")
            print("  d) Descargar app por numero (usa el numero mostrado)")
            print("  u) Actualizar app instalada (sin volver a pagar)")
            print("  s) Iniciar servidor AppStore")
            print("  n/p) Pagina siguiente/anterior")
            print("  b) Buscar por nombre")
            print("  q) Volver")

            io.write("\nSeleccion: ")
            local op = read_with_home()
            if op == "r" then
                entries = appstore_fetch_list(3)
                query = ""
                page = 1
            elseif op == "d" then
                io.write("Numero de app: ")
                local idx = tonumber(read())
                if idx and filtered[idx] then
                    descargar_app(filtered[idx])
                else
                    play_sound("error")
                end
            elseif op == "u" then
                io.write("Numero de app: ")
                local idx = tonumber(read())
                local entry = idx and filtered[idx] or nil
                local installed = entry and registry[entry.name] or nil
                if not entry then
                    play_sound("error")
                elseif not installed then
                    print("\n[] Debes comprar o descargar la app antes de actualizarla.")
                    play_sound("error")
                    wait()
                elseif not entry.version or compare_versions(installed.version, entry.version) >= 0 then
                    print("\n[i] Ya tienes la versión más reciente.")
                    wait()
                else
                    descargar_app(entry, true)
                end
            elseif op == "s" then
                app_appstore_server()
                entries = appstore_fetch_list(3)
                query = ""
                page = 1
            elseif op == "n" then
                if page < pages then page = page + 1 end
            elseif op == "p" then
                if page > 1 then page = page - 1 end
            elseif op == "b" then
                io.write("Texto a buscar: ")
                query = read() or ""
                page = 1
            elseif op == "q" then
                return
            end
        end
    end

    local listado = appstore_fetch_list(3)
    vista_listado(listado)
end

-- APP: DEVSTUDIO (CREAR APPS Y PUBLICAR)
local function app_devstudio()
    local function ask_ai_for_dev(prompt)
        if not is_ai_allowed() then
            return nil, "Tu dispositivo no tiene los recursos suficientes para abrir este archivo"
        end
        if capability.mode == "media" then
            local credits = load_ai_credits() or 0
            if credits <= 0 then
                return nil, "Créditos de IA agotados."
            end
            local cost = math.max(1, math.ceil(#tostring(prompt) / 200))
            if credits < cost then
                return nil, "Créditos insuficientes para esta solicitud."
            end
            save_ai_credits(credits - cost)
        end
        local server_id = ensure_ai_server()
        if not server_id then
            return nil, "No se encontró servidor AI disponible."
        end
        rednet.send(server_id, {action = "ASK", messages = {
            {role = "system", content = "Eres WorldAI, experto en CC:Tweaked y WorldWeb."},
            {role = "user", content = prompt}
        }, hw = load_hardware_config()}, "WORLDOS_AI")
        local timer = os.startTimer(8)
        while true do
            local ev = {os.pullEvent()}
            if ev[1] == "timer" and ev[2] == timer then
                return nil, "Tiempo de espera agotado."
            elseif ev[1] == "rednet_message" and ev[4] == "WORLDOS_AI" and ev[2] == server_id then
                local msg = ev[3]
                if type(msg) == "table" then
                    if msg.reply then return msg.reply, nil end
                    return nil, msg.error or "Error de IA"
                end
            end
        end
    end

    while true do
        cls()
        header("DEVSTUDIO")
        print("\n1) Crear archivo app")
        print("2) Editar archivo existente")
        print("3) IA: generar app")
        print("4) IA: mejorar app")
        print("5) Publicar app en Cloud Store")
        print("6) Volver")
        io.write("\nOpción:")
        local op = read_with_home()

        if op == "1" then
            io.write("\nNombre de archivo (sin .lua):")
            local name = read_with_home()
            if name ~= "" then
                local path = "/apps/" .. name .. ".lua"
                if not fs.exists(path) then
                    local h = fs.open(path, "w")
                    h.write("-- " .. name .. "\n")
                    h.close()
                end
                shell.run("edit", path)
            end
        elseif op == "2" then
            io.write("\nRuta del archivo:")
            local path = read_with_home()
            if path ~= "" and fs.exists(path) and not fs.isDir(path) then
                shell.run("edit", path)
            else
                print("\n[] Archivo no válido.")
                wait()
            end
        elseif op == "3" then
            io.write("\nNombre de la app:")
            local name = read_with_home()
            io.write("Descripción de la app: ")
            local prompt = read_with_home()
            if name ~= "" and prompt ~= "" then
                local code, err = ask_ai_for_dev("Genera código Lua de CC:Tweaked para una app llamada " .. name .. ". Responde solo código.\n" .. prompt)
                if code then
                    local path = "/apps/" .. name .. ".lua"
                    local h = fs.open(path, "w")
                    h.write(code)
                    h.close()
                    print("\n[] App creada en " .. path)
                    wait()
                else
                    print("\n[] " .. tostring(err))
                    wait()
                end
            end
        elseif op == "4" then
            io.write("\nRuta de app a mejorar:")
            local path = read_with_home()
            if path ~= "" and fs.exists(path) and not fs.isDir(path) then
                local h = fs.open(path, "r")
                local current = h.readAll() or ""
                h.close()
                io.write("Objetivo de mejora: ")
                local goal = read_with_home()
                local improved, err = ask_ai_for_dev("Mejora este código Lua para CC:Tweaked. Mantén compatibilidad. Objetivo: " .. goal .. "\nCODIGO:\n" .. current)
                if improved then
                    local w = fs.open(path, "w")
                    w.write(improved)
                    w.close()
                    print("\n[] Código mejorado y guardado.")
                else
                    print("\n[] " .. tostring(err))
                end
                wait()
            else
                print("\n[] Archivo no válido.")
                wait()
            end
        elseif op == "5" then
            io.write("\nRuta app a publicar:")
            local path = read_with_home()
            io.write("Nombre público: ")
            local pub_name = read_with_home()
            io.write("Versión (ej 1.0.0): ")
            local version = read_with_home()
            io.write("Descripción (ENTER para IA): ")
            local description = read_with_home()
            io.write("Precio: $")
            local price = tonumber(read_with_home()) or 0
            if path ~= "" and pub_name ~= "" and fs.exists(path) and not fs.isDir(path) then
                if description == "" then
                    local h = fs.open(path, "r")
                    local code = h.readAll() or ""
                    h.close()
                    local desc, err = ask_ai_for_dev("Crea una descripción corta para esta app CC:Tweaked. max 120 chars.\n" .. code)
                    description = desc or "App publicada"
                    if err then
                        description = "App publicada"
                    end
                end
                local apps = load_appstore_apps()
                local entry = {
                    name = pub_name,
                    pastebin = "",
                    description = description,
                    version = (version ~= "" and version or "1.0.0"),
                    price = price,
                    source_type = "file",
                    source_value = path
                }
                local replaced = false
                for i, app in ipairs(apps) do
                    if app.name == pub_name then
                        apps[i] = entry
                        replaced = true
                        break
                    end
                end
                if not replaced then table.insert(apps, entry) end
                save_appstore_apps(apps)
                HOST_STATE.appstore_cfg = load_appstore_cfg()
                HOST_STATE.appstore_enabled = true
                save_hosting_state({web = HOST_STATE.web_enabled, appstore = true})
                print("\n[] Publicada en Cloud Store. Ahora puedes abrir 'Tienda' y usar 's' para hostear panel.")
                wait()
            else
                print("\n[] Datos inválidos para publicar.")
                wait()
            end
        elseif op == "6" then
            return
        end
    end
end

-- APP: CREADOR DE WORLDCARDS (ADMIN)
local function app_crear_tarjetas()
    cls()
    header("EMISOR DE WORLDCARDS")
    
    print("")
    print("  Sistema de Emisión (Solo Admin)     ")
    print("")
    
    local drive = peripheral.find("drive")
    if not drive or not drive.isDiskPresent() then
        print("\n[] Por favor, inserte un disquete virgen.")
        play_sound("error")
        wait()
        return
    end
    
    print("\n1. Introduce el valor monetario ($) para la tarjeta:")
    io.write(" $ ")
    local valor = tonumber(read())
    
    if valor and valor > 0 then
        print("\n Escribiendo datos encriptados...")
        sleep(1)
        
        local card_path = drive.getMountPath() .. "/worldcard.data"
        local h = fs.open(card_path, "w")
        h.write(valor)
        h.close()
        
        drive.setDiskLabel("WorldCard: $" .. valor)
        
        print("\n[] WorldCard creada exitosamente.")
        print("\n Detalles:")
        print("   Valor: $" .. valor)
        print("   Serie: " .. os.getComputerID() .. "-" .. os.time())
        
        play_sound("cash")
        write_log("WorldCard creada: $" .. valor, "ADMIN")
    else
        print("\n[] Valor inválido.")
        play_sound("error")
    end
    wait()
end

-- APP: INSTALADOR DESDE DISQUETE
local function app_tienda_disquete()
    cls()
    header("INSTALADOR WORLDAPPS")
    
    local drive = peripheral.find("drive")
    if not drive or not drive.isDiskPresent() then
        print("\n[] No se detectó disco.")
        play_sound("error")
        wait()
        return
    end
    
    local apps_path = drive.getMountPath() .. "/apps"
    if not fs.exists(apps_path) then
        print("\n[] El disco no contiene carpeta /apps válida.")
        wait()
        return
    end
    
    local lista = fs.list(apps_path)
    if #lista == 0 then
        print("\n[i] La carpeta /apps está vacía.")
        wait()
        return
    end
    
    print("\n")
    print("  Aplicaciones Disponibles:            ")
    print("\n")
    
    for i, v in ipairs(lista) do
        print(" " .. i .. ")  " .. v)
    end
    
    print("\n" .. string.rep("-", 45))
    print("Escribe el número para instalar")
    print("o escribe 'todo' para instalar todas:")
    io.write(" ")
    local opcion = read()
    
    if opcion == "todo" then
        print("\n Instalando todas las aplicaciones...")
        for _, v in ipairs(lista) do
            fs.copy(apps_path .. "/" .. v, "/apps/" .. v)
            print("  Instalado: " .. v)
            sleep(0.2)
        end
        print("\n[] Proceso completado.")
        play_sound("success")
        write_log("Instaladas " .. #lista .. " apps desde disco", "INSTALL")
    else
        local n = tonumber(opcion)
        if n and lista[n] then
            fs.copy(apps_path .. "/" .. lista[n], "/apps/" .. lista[n])
            print("\n[] Se ha instalado: " .. lista[n])
            play_sound("success")
            write_log("App instalada: " .. lista[n], "INSTALL")
        else
            print("\n[] Selección inválida.")
            play_sound("error")
        end
    end
    wait()
end

-- File Explorer access policy (UI layer only). Core services keep the real fs API.
-- Future account manager: replace isAdministrator with a trusted session check.
local explorerFS = (function(raw)
    local denied = "Acceso denegado: archivo reservado al administrador"
    local function normalize(p)
        local path = raw.combine("", (tostring(p):gsub("\\", "/"))):gsub("^/+", ""):gsub("/+$", "")
        for part in path:gmatch("[^/]+") do if part == ".." then error(denied,0) end end
        return path
    end
    local function isAdministrator() return false end
    local reserved = { ["worldos.pass"]=true, ["world.pass"]=true,
        ["worldos.bankpin"]=true, ["worldos.money"]=true, ["worldcard.data"]=true }
    local running = shell.getRunningProgram and normalize(shell.getRunningProgram() or "") or ""
    local function protected(p)
        if isAdministrator() then return false end
        p = normalize(p)
        local lower = p:lower()
        if lower == "world_data" or lower:sub(1,11) == "world_data/"
            or lower == "startup" or lower:sub(1,8) == "startup/" or lower == "startup.lua"
            or (running ~= "" and lower == running:lower()) then return true end
        for part in lower:gmatch("[^/]+") do if reserved[part] then return true end end
        return false
    end
    local function check(p)
        p = normalize(p)
        if protected(p) then error(denied, 0) end
        return p
    end
    -- Directory operations must not expose or destroy a protected descendant.
    local function checkTree(p)
        p = check(p)
        if p == "" then error(denied, 0) end
        if running ~= "" and running:lower():sub(1,#p+1) == p:lower() .. "/" and not isAdministrator() then error(denied,0) end
        local pending = {p}
        while #pending > 0 do
            local current = check(table.remove(pending))
            if raw.exists(current) and raw.isDir(current) then
                for _, name in ipairs(raw.list(current)) do
                    pending[#pending+1] = raw.combine(current,name)
                end
            end
        end
        return p
    end
    local safe = {normalize=normalize, protected=protected, check=check, denied=denied,
        combine=raw.combine, getName=raw.getName, getDir=raw.getDir}
    for _,name in ipairs({"exists","isDir","isReadOnly","getSize","open"}) do
        safe[name] = function(p, ...) return raw[name](check(p), ...) end
    end
    safe.list = function(p)
        p = check(p)
        local visible = {}
        for _,name in ipairs(raw.list(p)) do
            if not protected(raw.combine(p,name)) then visible[#visible+1]=name end
        end
        return visible
    end
    safe.makeDir = function(p) p=check(p); if p=="" then error(denied,0) end; return raw.makeDir(p) end
    safe.delete = function(p) return raw.delete(checkTree(p)) end
    local function transfer(op,src,dst)
        src=checkTree(src); dst=checkTree(dst)
        return raw[op](src,dst)
    end
    safe.copy = function(a,b) return transfer("copy",a,b) end
    safe.move = function(a,b) return transfer("move",a,b) end
    return safe
end)(fs)

-- APP: EXPLORADOR DE ARCHIVOS
local function app_filemanager()
    local fs = explorerFS
    while true do
        cls()
        header("EXPLORADOR DE ARCHIVOS")
        
        print("")
        print("  Gestor de Sistema de Archivos       ")
        print("")
        print("")
        
        print(" OPERACIONES")
        print(" 1)  Listar contenido")
        print(" 2) ️  Eliminar archivo/carpeta")
        print(" 3)  Copiar archivo")
        print(" 4)  Crear carpeta")
        print(" 5)  Información de archivo")
        print(" 6)  Abrir archivo")
        print(" 7)  Editar archivo")
        print(" 8)  Renombrar archivo/carpeta")
        print(" 9)  Buscar por nombre")
        print("10)   Volver")
        
        io.write("\n Opción: ")
        local op = read()
        play_sound("click")
        
        if op == "9" or op == "10" then return end
        local ok, err = pcall(function()
        if op == "1" then
            cls()
            header("LISTADO DE ARCHIVOS")
            io.write("\nRuta (ENTER para raíz /): ")
            local ruta = read()
            if ruta == "" then ruta = "/" end
            
            print("\n Contenido de: " .. ruta)
            print(string.rep("=", 45))
            
            if fs.exists(ruta) and fs.isDir(ruta) then
                local contenido = fs.list(ruta)
                if #contenido == 0 then
                    print("(Carpeta vacía)")
                else
                    for _, item in ipairs(contenido) do
                        local full_path = fs.combine(ruta, item)
                        if fs.isDir(full_path) then
                            term.setTextColor(colors.yellow)
                            print(" " .. item)
                        else
                            term.setTextColor(colors.white)
                            local size = fs.getSize(full_path)
                            print(" " .. item .. " (" .. size .. " bytes)")
                        end
                    end
                    term.setTextColor(THEME.fg)
                end
            else
                print("[] Ruta inválida o no es un directorio.")
            end
            wait()
            
        elseif op == "2" then
            cls()
            header("ELIMINAR ARCHIVO")
            io.write("\nRuta completa del archivo: ")
            local ruta = read()
            
            if fs.exists(ruta) then
                print("\n️  ¿Está seguro de eliminar '" .. ruta .. "'? (s/n)")
                io.write(" ")
                local confirm = string.lower(read())
                
                if confirm == "s" or confirm == "si" then
                    fs.delete(ruta)
                    print("\n[] Eliminado correctamente.")
                    play_sound("success")
                    write_log("Archivo eliminado: " .. ruta, "FILE")
                else
                    print("\n[i] Operación cancelada.")
                end
            else
                print("\n[] El archivo no existe.")
                play_sound("error")
            end
            wait()
            
        elseif op == "3" then
            cls()
            header("COPIAR ARCHIVO")
            io.write("\nRuta Origen: ")
            local origen = read()
            io.write("Ruta Destino: ")
            local destino = read()
            
            if fs.exists(origen) then
                fs.copy(origen, destino)
                print("\n[] Archivo copiado correctamente.")
                play_sound("success")
                write_log("Archivo copiado: " .. origen .. " -> " .. destino, "FILE")
            else
                print("\n[] El archivo origen no existe.")
                play_sound("error")
            end
            wait()
            
        elseif op == "4" then
            cls()
            header("NUEVA CARPETA")
            io.write("\nNombre/ruta de la carpeta: ")
            local nombre = read()
            
            if nombre ~= "" then
                fs.makeDir(nombre)
                print("\n[] Carpeta creada correctamente.")
                play_sound("success")
                write_log("Carpeta creada: " .. nombre, "FILE")
            else
                print("\n[] Nombre inválido.")
            end
            wait()
            
        elseif op == "5" then
            cls()
            header("INFORMACIÓN DE ARCHIVO")
            io.write("\nRuta del archivo: ")
            local ruta = read()
            
            if fs.exists(ruta) then
                print("\n")
                print("  Información del Archivo              ")
                print("")
                print("  Ruta: " .. ruta)
                print("  Tipo: " .. (fs.isDir(ruta) and "Directorio" or "Archivo"))
                
                if not fs.isDir(ruta) then
                    print("  Tamaño: " .. fs.getSize(ruta) .. " bytes")
                end
                
                print("  Solo lectura: " .. (fs.isReadOnly(ruta) and "Sí" or "No"))
                print("")
            else
                print("\n[] El archivo no existe.")
            end
            wait()
            
        elseif op == "6" then
            cls()
            header("ABRIR ARCHIVO")
            io.write("\nRuta del archivo: ")
            local ruta = read()

            if ruta ~= "" then
                if fs.exists(ruta) and not fs.isDir(ruta) then
                    if ruta:sub(1, 6) == "/apps/" then
                        local app_name = fs.getName(ruta)
                        print("\n¿Desea abrir este archivo con la app '" .. app_name .. "'? (s/n)")
                        io.write(" ")
                        local confirm = string.lower(read())
                        if confirm ~= "s" and confirm ~= "si" then
                            print("\n[i] Operación cancelada.")
                            wait()
                            ruta = nil
                        end
                    end
                    if ruta then
                        run_external_app("/" .. fs.check(ruta), fs.getName(ruta))
                    end
                else
                    print("\n[] Ruta inválida o es un directorio.")
                    play_sound("error")
                    wait()
                end
            end
        elseif op == "7" then
            cls()
            header("EDITAR ARCHIVO")
            io.write("\nRuta del archivo: ")
            local ruta = read()

            if ruta ~= "" then
                if fs.exists(ruta) and not fs.isDir(ruta) then
                    shell.run("edit", "/" .. fs.check(ruta))
                    write_log("Archivo editado: " .. ruta, "FILE")
                else
                    print("\n[] Ruta inválida o es un directorio.")
                    play_sound("error")
                    wait()
                end
            end
        elseif op == "8" then
            cls()
            header("RENOMBRAR ARCHIVO")
            io.write("\nRuta actual: ")
            local origen = read()
            io.write("Nueva ruta/nombre: ")
            local destino = read()

            if origen ~= "" and destino ~= "" then
                if fs.exists(origen) then
                    fs.move(origen, destino)
                    print("\n[] Renombrado correctamente.")
                    play_sound("success")
                    write_log("Archivo renombrado: " .. origen .. " -> " .. destino, "FILE")
                else
                    print("\n[] La ruta no existe.")
                    play_sound("error")
                end
            else
                print("\n[] Datos inválidos.")
                play_sound("error")
            end
            wait()
        else
            play_sound("error")
        end
        end)
        if not ok then
            if tostring(err):find(fs.denied,1,true) then
                print("\n" .. fs.denied)
                play_sound("denied")
                wait()
            else error(err,0) end
        end
    end
end

-- APP: DESINSTALADOR DE APPS
local function app_admin_apps()
    cls()
    header("DESINSTALAR APLICACIONES")
    
    local lista = fs.list("/apps")
    
    if #lista == 0 then
        print("\n[i] No hay aplicaciones instaladas.")
        wait()
        return
    end
    
    print("\n")
    print("  Aplicaciones Instaladas:             ")
    print("\n")
    
    for i, v in ipairs(lista) do
        local size = fs.getSize("/apps/" .. v)
        print(" " .. i .. ")  " .. v .. " (" .. size .. " bytes)")
    end
    
    io.write("\n Número de app a eliminar: ")
    local n = tonumber(read())
    
    if n and lista[n] then
        print("\n️  ¿Confirmar desinstalación de '" .. lista[n] .. "'? (s/n)")
        io.write(" ")
        local confirm = string.lower(read())
        
        if confirm == "s" or confirm == "si" then
            fs.delete("/apps/" .. lista[n])
            print("\n[] Aplicación desinstalada correctamente.")
            play_sound("success")
            write_log("App desinstalada: " .. lista[n], "UNINSTALL")
        else
            print("\n[i] Operación cancelada.")
        end
    else
        print("\n[] Selección inválida.")
        play_sound("error")
    end
    wait()
end

-- APP: LANZADOR DE APPS INSTALADAS
local function app_instaladas()
    cls()
    header("MIS APLICACIONES")
    
    local lista = fs.list("/apps")
    
    if #lista == 0 then
        print("\n[i] No tienes aplicaciones instaladas.")
        print("\nPuedes conseguir apps mediante:")
        print("• Instalador desde disquete")
        print("• Pastebin")
        print("• Desarrollo propio")
        wait()
        return
    end
    
    print("\n")
    print("  Aplicaciones Disponibles:            ")
    print("\n")
    
    for i, v in ipairs(lista) do
        print(" " .. i .. ")  " .. v)
    end
    
    io.write("\n Elige número para ejecutar: ")
    local n = tonumber(read())
    
        if n and lista[n] then
            write_log("Ejecutando app: " .. lista[n], "APP")
            run_external_app("/apps/" .. lista[n], lista[n])
        else
            play_sound("error")
        end
end

-- APP: EJECUTAR DESDE DISCO (PORTABLE)
local function app_abrir_disquete()
    cls()
    header("EJECUCIÓN PORTABLE")
    
    local drive = peripheral.find("drive")
    if not drive or not drive.isDiskPresent() then
        print("\n[] No hay disco insertado.")
        play_sound("error")
        wait()
        return
    end
    
    local apps_path = drive.getMountPath() .. "/apps"
    if not fs.exists(apps_path) then
        print("\n[] El disco no tiene carpeta /apps.")
        wait()
        return
    end
    
    local lista = fs.list(apps_path)
    if #lista == 0 then
        print("\n[i] Carpeta vacía.")
        wait()
        return
    end
    
    print("\n")
    print("  Apps Portables en Disco:             ")
    print("\n")
    
    for i, v in ipairs(lista) do
        print(" " .. i .. ")  " .. v)
    end
    
    io.write("\n Número a ejecutar: ")
    local n = tonumber(read())
    
        if n and lista[n] then
            write_log("Ejecutando app portable: " .. lista[n], "APP")
            run_external_app(apps_path .. "/" .. lista[n], lista[n])
        else
            play_sound("error")
        end
end

-- APP: WORLDAS 2.0 - ASISTENTE VIRTUAL MEJORADO
local function app_worldas()
    cls()
    header("WORLDAS 3.0")
    play_sound("transition")

    local w, _ = term.getSize()
    draw_ios_card(2, 5, w - 4, 6)
    term.setCursorPos(4, 6)
    term.setTextColor(THEME.muted)
    term.write("Estado rapido")
    term.setCursorPos(4, 7)
    term.setTextColor(THEME.fg)
    term.write("Hora: " .. textutils.formatTime(os.time("local"), true))
    term.setCursorPos(4, 8)
    term.write("Saldo: $" .. getSaldo())
    term.setCursorPos(4, 9)
    term.write("Red: " .. (modem_present and "Online" or "Offline"))

    term.setTextColor(THEME.accent)
    term.setCursorPos(1, 12)
    print("Comandos destacados (apps)")
    term.setTextColor(THEME.fg)
    print(" chat / worldchat    Abrir chat P2P")
    print(" banco / saldo       WorldPay Banking")
    print(" web / internet      Navegador WorldWeb")
    print(" impresora / imprimir Sistema de impresion")
    print(" apps / instaladas   Mis aplicaciones")
    print(" antivirus           WorldGuard")
    print("")
    term.setTextColor(THEME.accent)
    print("Comandos sistema y utilidades")
    term.setTextColor(THEME.fg)
    print(" config / ajustes    Configuracion")
    print(" archivos / explorador Gestor de archivos")
    print(" logs                Ver registros")
    print(" hora / reloj        Hora local")
    print(" calc [op]           Calculadora rapida")
    print(" tema [nombre]       Cambiar tema")
    print(" estado              Estado resumido")
    print(" salir               Cerrar asistente")
    print(string.rep("─", w))

    write_log("WorldAS iniciado", "APP")
    
    while true do
        print("")
        term.setTextColor(THEME.accent)
        io.write("WorldAS > ")
        term.setTextColor(THEME.fg)
        local input = string.lower(read())
        
        if input == "salir" or input == "exit" or input == "adios" then
            print("\n Hasta pronto.")
            play_sound("success")
            sleep(1)
            write_log("WorldAS cerrado", "APP")
            return
            
        elseif input == "ayuda" or input == "help" then
            print("\n Volviendo a mostrar la lista de comandos...")
            sleep(1)
            return app_worldas()
        elseif input == "estado" then
            print("\n Estado del sistema:")
            print(" Hora: " .. textutils.formatTime(os.time("local"), true))
            print(" Red: " .. (modem_present and "Online" or "Offline"))
            print(" Saldo: $" .. getSaldo())
            local remaining = capability_time_remaining()
            if capability.mode == "media" and remaining then
                print(" Recursos avanzados: " .. capability_format_duration(remaining) .. " restantes")
            elseif capability.mode == "baja" then
                print(" Recursos avanzados: desactivados")
            else
                print(" Recursos avanzados: activos")
            end
            play_sound("menu")
            
        elseif input:find("chat") or input:find("worldchat") then
            print(" Abriendo WorldChat...")
            play_sound("click")
            sleep(0.5)
            app_chat()
            cls()
            header("WORLDAS 3.0")
            
        elseif input:find("banco") or input:find("saldo") or input:find("dinero") then
            local saldo = getSaldo()
            print("\n Tu saldo actual es: $" .. saldo)
            print("\n¿Deseas abrir el banco? (s/n)")
            io.write(" ")
            if string.lower(read()) == "s" then
                os.queueEvent("worldos_open_bank")
                cls()
                header("WORLDAS 3.0")
            end
            
        elseif input:find("web") or input:find("navegar") or input:find("internet") then
            print(" Abriendo navegador WorldWeb...")
            play_sound("click")
            sleep(0.5)
            app_web_browser()
            cls()
            header("WORLDAS 3.0")
            
        elseif input:find("impresora") or input:find("imprimir") then
            print(" Abriendo sistema de impresión...")
            play_sound("click")
            sleep(0.5)
            app_impresora()
            cls()
            header("WORLDAS 3.0")
            
        elseif input:find("apps") or input:find("instaladas") or input:find("aplicaciones") then
            print(" Abriendo lanzador de aplicaciones...")
            play_sound("click")
            sleep(0.5)
            app_instaladas()
            cls()
            header("WORLDAS 3.0")
            
        elseif input:find("antivirus") or input:find("escanear") or input:find("worldguard") then
            print(" Iniciando WorldGuard Antivirus...")
            play_sound("click")
            sleep(0.5)
            app_antivirus()
            cls()
            header("WORLDAS 3.0")
            
        elseif input:find("config") or input:find("ajustes") or input:find("configuracion") then
            print(" Abriendo configuración del sistema...")
            play_sound("click")
            sleep(0.5)
            app_config()
            cls()
            header("WORLDAS 3.0")
            
        elseif input:find("archivos") or input:find("explorador") or input:find("files") then
            print(" Abriendo explorador de archivos...")
            play_sound("click")
            sleep(0.5)
            app_filemanager()
            cls()
            header("WORLDAS 3.0")
            
        elseif input:find("logs") or input:find("registros") then
            print("\n Últimas entradas del registro:\n")
            if fs.exists("/world_data/logs/system.log") then
                local h = fs.open("/world_data/logs/system.log", "r")
                local lines = {}
                local line = h.readLine()
                while line do
                    table.insert(lines, line)
                    line = h.readLine()
                end
                h.close()
                
                local start = math.max(1, #lines - 9)
                for i = start, #lines do
                    print(lines[i])
                end
            else
                print("[i] No hay logs disponibles.")
            end
            
        elseif input:find("hora") or input:find("reloj") or input:find("time") then
            local time = textutils.formatTime(os.time("local"), true)
            local day = os.day()
            print("\n Hora actual: " .. time)
            print(" Día: " .. day)
            
        elseif input:find("calc") then
            local expr = input:sub(6)
            if expr ~= "" then
                local success, result = pcall(function()
                    return load("return " .. expr)()
                end)
                
                if success then
                    print("\n Resultado: " .. tostring(result))
                else
                    print("\n[] Error en la expresión matemática")
                    play_sound("error")
                end
            else
                print("\n Uso: calc [operación]")
                print("Ejemplo: calc 5 * 8 + 12")
            end
            
        elseif input:find("tema") then
            local theme = input:match("tema%s+(%w+)")
            if theme then
                if theme == "oscuro" or theme == "claro" or theme == "matrix" or theme == "ocean" then
                    SET_THEME(theme)
                    print("\n Tema cambiado a: " .. theme)
                    print("Los cambios se aplicarán al volver al menú.")
                    play_sound("success")
                else
                    print("\n[] Tema no reconocido")
                    print("Temas disponibles: oscuro, claro, matrix, ocean")
                end
            else
                print("\n Uso: tema [nombre]")
                print("Ejemplo: tema matrix")
            end
            
        elseif input:find("info") or input:find("acerca") or input:find("version") then
            print("\n")
            print("     WORLDOS " .. WORLDOS_VERSION .. " QUANTUM EDITION      ")
            print("")
            print("  ID Terminal: " .. os.getComputerID())
            print("  Etiqueta: " .. (os.getComputerLabel() or "Sin nombre"))
            print("  Arquitectura: Parallel API")
            print("  Motor UI: Quantum v2.0")
            print("  Red: " .. (modem_present and "Online" or "Offline"))
            print("")
            
        elseif input == "" then
            -- No hacer nada si se presiona enter vacío
            
        else
            print(" Comando no reconocido: '" .. input .. "'")
            print("Escribe 'ayuda' para ver la lista de comandos.")
            play_sound("error")
        end
    end
end

-- ============================================================
-- 10. KERNEL DEL SISTEMA (MENÚ PRINCIPAL)
-- ============================================================
local function build_desktop_items()
    local cfg = load_desktop_config()
    local items = {
        {title = "Configuracion", meta = "Sistema", action = app_config},
        {title = "Tienda", meta = "Cloud", action = app_appstore_client},
        {title = "WorldWeb", meta = "Internet", action = app_web_browser}
    }

    for _, shortcut in ipairs(cfg.shortcuts or {}) do
        table.insert(items, {
            title = shortcut.name,
            meta = "Acceso directo",
            action = function()
                shell.run(shortcut.cmd)
            end
        })
    end

    local installed = fs.list("/apps")
    for _, app in ipairs(installed) do
        if not fs.isDir("/apps/" .. app) then
        table.insert(items, {
            title = app,
            meta = "App", path = "/apps/" .. app,
            action = function()
                run_external_app("/apps/" .. app, app)
            end
        })
        end
    end

    return items
end



perform_system_update = function()
    cls()
    header("ACTUALIZAR SISTEMA")
    print("")
    print("Se descargará la última versión de WorldOS")
    print("desde Pastebin ID: " .. WORLDOS_UPDATE_PASTEBIN)
    print("")
    io.write("¿Continuar? (s/n): ")
    local confirm = string.lower(read_with_home() or "")
    if confirm ~= "s" and confirm ~= "si" then
        print("\n[i] Actualización cancelada.")
        wait()
        return false
    end

    print("\nConectando con Pastebin...")
    sleep(0.6)

    if fs.exists(WORLDOS_UPDATE_TARGET) then
        fs.delete(WORLDOS_UPDATE_TARGET)
    end

    local ok = shell.run("pastebin", "get", WORLDOS_UPDATE_PASTEBIN, WORLDOS_UPDATE_TARGET)
    if ok and fs.exists(WORLDOS_UPDATE_TARGET) then
        print("\n[] Actualización instalada correctamente.")
        print("Reiniciando en 2 segundos...")
        write_log("Sistema actualizado desde Pastebin " .. WORLDOS_UPDATE_PASTEBIN, "UPDATE")
        play_sound("success")
        sleep(2)
        os.reboot()
        return true
    end

    print("\n[] Error al descargar la actualización.")
    print("Verifica conexión de red y comando pastebin.")
    write_log("Error al actualizar desde Pastebin " .. WORLDOS_UPDATE_PASTEBIN, "ERROR")
    play_sound("error")
    wait()
    return false
end

local function run_system_update_stub()
    return perform_system_update()
end

function control_center()
    while true do
        cls()
        header("CENTRO DE CONTROL")
        print("")
        print(" 1) Notificaciones: " .. (notifications_enabled and "ACTIVADAS" or "DESACTIVADAS"))
        print(" 2) Ver últimas notificaciones")
        print(" 3) Reiniciar equipo")
        print(" 4) Apagar equipo")
        print(" 5) Actualizar sistema")
        print(" 6) Volver")
        io.write("\n Opción: ")
        local op = string.lower(read_with_home())
        if op == "1" then
            notifications_enabled = not notifications_enabled
            save_notifications_cfg()
            print("\n[] Notificaciones " .. (notifications_enabled and "activadas" or "desactivadas") .. ".")
            sleep(1)
        elseif op == "2" then
            cls()
            header("NOTIFICACIONES")
            if #notification_history == 0 then
                print("\n[i] No hay notificaciones registradas.")
            else
                local start = math.max(1, #notification_history - 9)
                print("")
                for i = start, #notification_history do
                    local n = notification_history[i]
                    print("[" .. n.time .. "] " .. n.msg)
                end
            end
            wait()
        elseif op == "3" then
            write_log("Reinicio desde Centro de Control", "SYSTEM")
            os.reboot()
        elseif op == "4" then
            write_log("Apagado desde Centro de Control", "SYSTEM")
            os.shutdown()
        elseif op == "5" then
            run_system_update_stub()
        elseif op == "6" then
            return
        else
            play_sound("error")
        end
    end
end

function run_external_app(path, title)
    os.queueEvent("worldos_launch_app",path,title or fs.getName(path))
end

-- WorldOS Quantum GPU: window compositor for the existing WorldOS applications.
-- This function is intentionally self-contained to avoid adding globals.
-- Compile the GPU engine separately: Cobalt has a limited active-local budget.
-- It receives the WorldOS services as arguments, not through outer locals.
local worldgpu_desktop = assert(load([==[
return function(items, getExtras, allowed, blocked, control, balance, version, worldas, svc)
    local gpu = peripheral.find('directgpu')
    if not gpu then return false end
    local parent = term.current()
    local id
    local function main()
        local TITLE,TASK=26,34
        local cols,rows=51,19 -- Keep the original Advanced Computer app layout.
        local W,H,fontSize,cw,ch,pixelFont
        local function release()
            if type(id)=='number' and id>=0 then pcall(gpu.removeDisplay,id) end
            id=nil
        end
        local function openDisplay(w,h)
            local ok,newId=pcall(gpu.createDisplay,'gui',w,h)
            if not ok or type(newId)~='number' or newId<0 then return false end
            id=newId
            local success,info=pcall(gpu.getDisplayInfo,id)
            if not success or type(info)~='table' then info={} end
            W,H=math.floor(tonumber(info.pixelWidth) or w),math.floor(tonumber(info.pixelHeight) or h)
            if W<500 or H<300 then release(); return false end
            return true
        end
        local function fits(c,h)
            return math.ceil(cols*c)+12<=W and rows*h+TITLE+TASK+12<=H
        end
        local function chooseNativeFont()
            if not gpu.measureText then return false end
            for size=11,8,-1 do
                local ok,m=pcall(gpu.measureText,string.rep('M',cols),'Monospaced',size,'plain')
                if ok and type(m)=='table' and type(m.width)=='number' and type(m.height)=='number'
                    and m.width>0 and m.height>0 then
                    local c,h=m.width/cols,math.max(size+1,math.ceil(m.height))
                    if fits(c,h) then fontSize,cw,ch=size,c,h; return true end
                end
            end
            return false
        end
        -- Prefer the already proven 640x360 GUI. If native metrics cannot fit,
        -- try a larger framebuffer before falling back to a fixed pixel font.
        local resolutions={{640,360},{800,450},{960,540}}
        for _,r in ipairs(resolutions) do
            if openDisplay(r[1],r[2]) then
                if chooseNativeFont() then break end
                if not gpu.measureText then break end
                release()
            end
        end
        if not id then
            for _,r in ipairs(resolutions) do if openDisplay(r[1],r[2]) then break end end
        end
        if not id then error('DirectGPU GUI no disponible (640x360 / 800x450 / 960x540)') end
        if not fontSize then
            pixelFont=true; fontSize,cw,ch=9,6,10
        end
        if gpu.enableMouseEvents then pcall(gpu.enableMouseEvents,id,true) end
        if gpu.clearEvents then pcall(gpu.clearEvents,id) end
        local C={bg={191,215,244},bar={239,244,251},frame={231,237,246},panel={248,250,253},card={227,235,247},accent={20,101,207},white={255,255,255},ink={26,38,58},muted={82,102,133},red={190,52,67},green={21,132,96},shadow={131,157,194}}
        local function rect(x,y,w,h,c)
            x,y,w,h=math.floor(x),math.floor(y),math.floor(w),math.floor(h)
            local x2,y2=math.min(W,x+w),math.min(H,y+h)
            x,y=math.max(0,x),math.max(0,y)
            if x2>x and y2>y then gpu.fillRect(id,x,y,x2-x,y2-y,c[1],c[2],c[3]) end
        end
        local function round(x,y,w,h,r,c)
            if gpu.drawRoundedRect and x>=0 and y>=0 and x+w<=W and y+h<=H then gpu.drawRoundedRect(id,x,y,w,h,r,c[1],c[2],c[3],true) else rect(x,y,w,h,c) end
        end
        local function text(s,x,y,size,c,bold,font)
            c=c or C.white
            gpu.drawText(id,tostring(s),math.floor(x),math.floor(y),c[1],c[2],c[3],font or 'Arial',size or 12,bold and 'bold' or 'plain')
        end
        local function clean(s) return (tostring(s):gsub('[^\32-\126]','?')) end
        local function short(s,n) s=clean(s); return #s>n and s:sub(1,n-3)..'...' or s end
        local function inside(x,y,a,b,w,h) return x>=a and x<a+w and y>=b and y<b+h end
        local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
        local function button(s,x,y,w,h,col)
            round(x,y,w,h,4,col or C.card); text(s,x+7,y+math.floor((h-13)/2),12,(col==C.accent or col==C.red) and C.white or C.ink,true)
        end
        -- Compact bitmap fallback; only allocated if native fonts cannot fit.
        local glyphs
        do
            glyphs={
            '00000000000000000000',
            '00040404040400040000',
            '000a0a00000000000000',
            '0014143f0a1f0a060000',
            '00041e06061c140e0400',
            '00070517041a14180000',
            '000e0202061d1b1e0000',
            '00040400000000000000',
            '08040404040404080000',
            '04040408080404040000',
            '00160c0c160000000000',
            '00000004041f04040000',
            '00000000000000040404',
            '00000000000e00000000',
            '00000000000000040000',
            '00100808040402020000',
            '000e1a1217121a0e0000',
            '000e0c0c0c0c0c1e0000',
            '000e1a180804021e0000',
            '000e1a180c18180e0000',
            '00080c0c0a0a1f080000',
            '000e02020e18180f0000',
            '000c02020f12120e0000',
            '001f0808080404040000',
            '000e1a1a0e12120e0000',
            '000e1a1a1e10180e0000',
            '00000004000000040000',
            '00000004000000040404',
            '00000018060618000000',
            '000000001f001f000000',
            '000000031c1c03000000',
            '000e1808040400040000',
            '00001e121d151d021c00',
            '000c0c0a0a1a1f110000',
            '000e12120e12121e0000',
            '001c02020202021c0000',
            '000f1b1313131b0f0000',
            '001e02021e02021e0000',
            '001e02021e0202020000',
            '001c02031b13121c0000',
            '001313131f1313130000',
            '001e04040404041e0000',
            '000c08080808080f0000',
            '00130b07070b1b130000',
            '000202020202021e0000',
            '00131b1b1d1511110000',
            '00131317171b1b1b0000',
            '000e1a1313131a0e0000',
            '000e12120e0202020000',
            '000e1a1313131a0e0800',
            '000f1b1b0f0b13130000',
            '000e02020e10100e0000',
            '001f0404040404040000',
            '0012121212121a0e0000',
            '0011121a0a0a0c0c0000',
            '001111151d1a1a1a0000',
            '00120a0c0c0e1a110000',
            '00111a0e040404040000',
            '001e10080404021e0000',
            '0c0404040404040c0000',
            '00020204040808100000',
            '0e0c0c0c0c0c0c0e0000',
            '000c1200000000000000',
            '0000000000000000003f',
            '06040000000000000000',
            '0000000e101e1a1e0000',
            '0202020e1212120e0000',
            '0000001c0202021c0000',
            '1010101e1a131a1e0000',
            '0000000e121f021e0000',
            '1804041e040404040000',
            '0000001e1a131a1e180e',
            '0202020e1a1212120000',
            '040000060404041e0000',
            '0800000e080808080c06',
            '0202021a0e0e0a120000',
            '060404040404041c0000',
            '0000001f151515150000',
            '0000000e1a1212120000',
            '0000000e1a121a0e0000',
            '0000000e1212120e0202',
            '0000001e1a121a1e1010',
            '0000001e060606060000',
            '0000000e020e180e0000',
            '0000041f0404041c0000',
            '0000001212121a1e0000',
            '000000131a0a0c0c0000',
            '00000011151f1a1a0000',
            '000000120e040e120000',
            '00000012120a0c040406',
            '0000001e0804021e0000',
            '18040406040404180000',
            '04040404040404040400',
            '060404180c0404060000',
            '00000000161800000000',
            }
            for i,s in ipairs(glyphs) do
                local rowsBits={}
                for y=1,10 do rowsBits[y]=tonumber(s:sub(y*2-1,y*2),16) end
                glyphs[i]=rowsBits
            end
        end
        local function terminalText(s,x,y,c,scale)
            if not scale and not pixelFont then text(s,x,y,fontSize,c,false,'Monospaced'); return end
            scale=scale or 1
            for row=1,10 do
                local startRun
                for i=1,#s do
                    local bits=glyphs[(s:byte(i) or 63)-31] or glyphs[32]
                    for col=0,5 do
                        local pos=(i-1)*6+col
                        local lit=math.floor(bits[row]/2^col)%2==1
                        if lit and not startRun then startRun=pos
                        elseif not lit and startRun then rect(x+math.floor(startRun*scale),y+math.floor((row-1)*scale),math.max(1,math.floor(pos*scale)-math.floor(startRun*scale)),math.max(1,math.floor(row*scale)-math.floor((row-1)*scale)),c); startRun=nil end
                    end
                end
                if startRun then rect(x+math.floor(startRun*scale),y+math.floor((row-1)*scale),math.max(1,math.floor(#s*6*scale)-math.floor(startRun*scale)),math.max(1,math.floor(row*scale)-math.floor((row-1)*scale)),c) end
            end
        end
        local appW,appH=math.ceil(cols*cw)+12,rows*ch+TITLE+10
        local windows={}
        local nativeWindows, nativeOpen = {}, nil
        local launcher={kind='launcher',title='Inicio',x=math.floor((W-440)/2),y=H-TASK-math.min(280,H-TASK-12)-7,w=440,h=math.min(280,H-TASK-12),page=1,hidden=true}
        local about={kind='about',title='Acerca de WorldOS',x=W-252,y=42,w=238,h=148,hidden=true}
        local settings={kind='settings',title='Configuracion',x=25,y=22,w=math.min(570,W-30),h=math.min(288,H-TASK-12),hidden=true,tab='Sistema',page=1}
        local active,app,drag,press,appMouse
        local pm={next=0,limit=8,processes={},payment=nil,notice=nil}
        local full=nil
        local form=nil
        local configHits={}
        local cfgMessage='' 
        local running,dirty,debug=true,true,false
        local status='Listo'; local lastEvent='--'; local eventCount=0
        local function constrain(w)
            w.x=clamp(math.floor(w.x),0,W-w.w); w.y=clamp(math.floor(w.y),0,H-TASK-w.h)
        end
        local function remove(w)
            for i=#windows,1,-1 do if windows[i]==w then table.remove(windows,i); break end end
        end
        local function focus(w)
            if full and full~=w then full=nil end
            local wasHidden=w.hidden
            if active and active~=w and active.kind=='bank' then active.confirm=nil end
            if active~=w and form and form.owner and form.owner~=w then form=nil end
            remove(w); windows[#windows+1]=w; w.hidden=false; active=w; if w.kind=='app' then app=w end; dirty=true
            if wasHidden and not w.restore then
                local target=w.y; w.y=math.min(H-TASK-w.h,w.y+15)
                if w.y~=target then w.anim={target=target} end
            end
        end
        local function refocus()
            active=nil
            for i=#windows,1,-1 do if not windows[i].hidden then active=windows[i]; break end end
        end
        local function close(w)
            if not w then return end
            if w.kind=='bank' and w.pending then pm.bank.message(w,'Espera a que termine la solicitud',true); return end
            if full==w then full=nil end
            if w==settings or (form and form.owner==w) then form=nil end
            if w.anim then w.y=w.anim.target; w.anim=nil end
            if drag and drag.w==w then drag=nil end
            if appMouse and appMouse.w==w then appMouse=nil end
            if w.kind=='app' then
                if pm.payment and pm.payment.owner==w then pm.payment=nil end
                for timer in pairs(w.timers or {}) do pcall(os.cancelTimer,timer) end
                w.closed=true; pm.processes[w.pid]=nil; if app==w then app=nil; for _,p in pairs(pm.processes) do if not app or p.pid>app.pid then app=p end end end
                remove(w); status='Aplicacion cerrada' else w.hidden=true; if w.kind=='guard' then w.scanning=false elseif w.kind=='bank' then pm.bank.reset(w) end end
            if active==w then refocus() end; dirty=true
        end
        local function minimize(w)
            if full==w then full=nil end
            if w.anim then w.y=w.anim.target; w.anim=nil end
            if form and form.owner==w then form=nil end
            if w.kind=='bank' then w.confirm=nil end
            w.hidden=true; if active==w then refocus() end; dirty=true
        end
        local function toggle(w)
            if w.hidden or active~=w then focus(w) else minimize(w) end
        end
        local function maximize(w)
            if not w or w.kind=='launcher' then return end
            if w.anim then w.y=w.anim.target; w.anim=nil end
            if full==w then full=nil end
            if w.restore then
                w.x,w.y,w.w,w.h=table.unpack(w.restore); w.restore=nil
            else
                w.restore={w.x,w.y,w.w,w.h}; w.x,w.y,w.w,w.h=0,0,W,H-TASK
            end
            constrain(w); dirty=true
        end
        local function fullScreen(w)
            if full then full=nil; dirty=true; return end
            if w and (w.kind=='app' or w.kind=='files' or w.kind=='guard' or w.kind=='bank') then full=w; focus(w); dirty=true end
        end
        local function allItems()
            local t={}
            for _,v in ipairs(items) do t[#t+1]=v end
            t[#t+1]={title='Centro de control',meta='Sistema',action=control}
            t[#t+1]={title='WorldAS',meta='Consola',action=worldas}
            t[#t+1]={title='Procesos',meta='Sistema'}
            t[#t+1]={title='CraftOS Shell',meta='Consola',action=function() shell.run('shell') end}
            for _,v in ipairs(getExtras()) do
                if v.meta=='App' or v.meta=='Acceso directo' then t[#t+1]=v end
            end
            return t
        end
        local catalog=allItems()
        local desktop={items={},page=1,signature='',hits={},taskHits={},startHits={}}
        local function refreshDesktop()
            local entries,names={},{}
            for _,v in ipairs(getExtras()) do
                if v.meta=='App' or v.meta=='Acceso directo' then
                    entries[#entries+1]=v; names[#names+1]=v.meta..':'..v.title
                end
            end
            table.sort(entries,function(a,b) return a.title:lower()<b.title:lower() end)
            table.sort(names)
            local sig=table.concat(names,'\0')
            desktop.items=entries
            if sig~=desktop.signature then desktop.signature=sig; catalog=allItems(); dirty=true end
        end
        refreshDesktop()
        local function visualState(w)
            local b=w.buffer
            local parts={}
            for row=1,rows do
                local s,fg,bg=b.getLine(row)
                parts[#parts+1]=s; parts[#parts+1]=fg; parts[#parts+1]=bg
            end
            for i=0,15 do
                local r,g,bl=b.getPaletteColor(2^i)
                parts[#parts+1]=tostring(r)..','..tostring(g)..','..tostring(bl)
            end
            if b.getCursorBlink() then
                local x,y=b.getCursorPos(); parts[#parts+1]=tostring(x)..','..tostring(y)
            end
            return table.concat(parts,'\0')
        end
        local function resumeApp(w,...)
            if w.closed or w.done then return end
            local event=select(1,...)
            if w.path and event=='timer' then local token=select(2,...); if not w.timers[token] then return end; w.timers[token]=nil end
            if w.path and event and event~='timer' and event~='key' and event~='key_up' and event~='char' and event~='paste' and event~='mouse_click' and event~='mouse_up' and event~='mouse_drag' and event~='mouse_scroll' and event~='__worldos_payment' then return end
            local ev=select(1,...)
            if ev and w.filter and w.filter~=ev and ev~='terminate' then return end
            local beforeStatus=status
            local previous=term.redirect(w.redirect or w.buffer)
            local ok,filter=coroutine.resume(w.co,...)
            w.redirect=term.current(); term.redirect(previous)
            if not ok then
                if tostring(filter):find('GO_HOME',1,true) then close(w); return end
                w.done=true; w.canvas=nil; status='Error de aplicacion'
                w.buffer.setBackgroundColor(colors.black); w.buffer.setTextColor(colors.red)
                w.buffer.clear(); w.buffer.setCursorPos(1,1); w.buffer.write('Error:')
                w.buffer.setCursorPos(1,2); w.buffer.write(short(filter,cols))
            elseif coroutine.status(w.co)=='dead' then
                w.done=true; status='Aplicacion finalizada'
            else w.filter=filter; if filter=='__worldos_close' then close(w); return end end
            if w.done then for timer in pairs(w.timers or {}) do pcall(os.cancelTimer,timer) end; w.timers={} end
            local visual=w.canvas and 'canvas' or visualState(w)
            if status~=beforeStatus or (not w.hidden and visual~=w.visual) then dirty=true end
            w.visual=visual
        end
-- Per-process APIs: deliberately no raw GPU, network, shell or system filesystem.
function pm.api(w)
    local function copy(t) local r={} for k,v in pairs(t or {}) do r[k]=v end return r end
    local function str(v,n) assert(type(v)=='string','Se esperaba texto'); return v:sub(1,n) end
    local function num(v,min,max) assert(type(v)=='number' and v==v and v>=min and v<=max,'Numero fuera de rango'); return v end
    local function key(k) assert(type(k)=='string' and #k<=64 and k:match('^[%w_.%-]+$') and k~='.' and k~='..','Clave invalida'); return k end
    local root='/world_data/appdata/'..(w.path:gsub('.',function(c) return ('%02x'):format(c:byte()) end))
    local data={}
    function data.read(k)
        local p=root..'/'..key(k); if not fs.exists(p) then return nil end
        local h=assert(fs.open(p,'r')); local s=h.readAll(); h.close(); return s
    end
    function data.write(k,v)
        k=key(k); assert(type(v)=='string' and #v<=65536,'Maximo 64 KiB por archivo')
        if not fs.exists(root) then fs.makeDir(root) end
        local p=root..'/'..k; local total=0
        for _,name in ipairs(fs.list(root)) do if name~=k then total=total+fs.getSize(root..'/'..name) end end
        assert(total+#v<=262144,'Cuota de 256 KiB agotada')
        local h=assert(fs.open(p,'w')); h.write(v); h.close(); return true
    end
    function data.delete(k) local p=root..'/'..key(k); if fs.exists(p) then fs.delete(p) end end
    function data.list() return fs.exists(root) and fs.list(root) or {} end
    local osapi={clock=os.clock,time=os.time,day=os.day,epoch=os.epoch,version=os.version,getComputerID=os.getComputerID,getComputerLabel=os.getComputerLabel}
    function osapi.pullEventRaw(filter) return coroutine.yield(filter) end
    function osapi.pullEvent(filter) local e=table.pack(coroutine.yield(filter)); if e[1]=='terminate' then error('Terminated',0) end; return table.unpack(e,1,e.n) end
    function osapi.startTimer(s) s=num(s,0,86400); local n=0; for _ in pairs(w.timers) do n=n+1 end; assert(n<64,'Demasiados temporizadores'); local t=os.startTimer(s); w.timers[t]=true; return t end
    function osapi.cancelTimer(t) if w.timers[t] then os.cancelTimer(t); w.timers[t]=nil end end
    local function sleepApp(s) local t=osapi.startTimer(s or 0); repeat local _,id=osapi.pullEvent('timer') until id==t end
    local api={version='1.0',system={},storage=data,pay={},ui={},audio={}}
    function api.system.info() return {version=version,apiVersion=api.version,id=os.getComputerID(),label=os.getComputerLabel(),pid=w.pid} end
    function api.system.notify(message) pm.notice={title=w.title,message=clean(str(message,100)),untilTime=os.clock()+3}; dirty=true end
    function api.system.setTitle(title) w.title=clean(str(title,45)); dirty=true end
    function api.system.close() coroutine.yield('__worldos_close') end
    function api.pay.request(amount,destination,description)
        num(amount,0.01,100000000); assert(math.abs(amount*100-math.floor(amount*100+0.5))<0.00001,'Maximo dos decimales')
        num(destination,0,2147483647); assert(destination%1==0 and destination~=os.getComputerID(),'Destino invalido')
        description=clean(str(description or 'Compra en aplicacion',90))
        if pm.payment then return false,'Hay otro pago pendiente' end
        if w.hidden or active~=w then return false,'La aplicacion debe estar en primer plano' end
        pm.payment={owner=w,amount=amount,destination=destination,description=description,ignoreRelease=pm.down==true}; dirty=true
        local _,ok,msg=coroutine.yield('__worldos_payment'); return ok,msg
    end
    function api.audio.note(instrument,pitch,volume)
        local valid={harp=true,bit=true,bass=true,bell=true,pling=true,hat=true,chime=true}
        assert(valid[instrument],'Instrumento invalido'); num(pitch,0,24); num(volume or 1,0,1)
        if w.lastSound and os.clock()-w.lastSound<0.05 then return false end
        w.lastSound=os.clock(); local s=peripheral.find('speaker'); if not s then return false end
        return s.playNote(instrument,volume or 1,pitch)
    end
    local ui=api.ui
    local function rgb(c) if type(c)=='number' then num(c,0,0xffffff); return {math.floor(c/65536)%256,math.floor(c/256)%256,math.floor(c)%256} end; error('Color RGB numerico requerido') end
    local function append(a) assert(w.pending,'Llama primero a ui.begin'); assert(#w.pending<256,'Maximo 256 comandos por frame'); w.pending[#w.pending+1]=a end
    function ui.begin(bg) w.pending={{kind='rect',x=0,y=0,w=320,h=180,c=rgb(bg or 0xf8fafd)}} end
    function ui.size() return 320,180 end
    function ui.rect(x,y,a,b,c) append({kind='rect',x=num(x,0,320),y=num(y,0,180),w=num(a,0,320-x),h=num(b,0,180-y),c=rgb(c)}) end
    function ui.text(s,x,y,c,size) append({kind='text',s=clean(str(s,100)),x=num(x,0,319),y=num(y,0,179),c=rgb(c or 0x1a263a),size=num(size or 12,6,24)}) end
    function ui.button(s,x,y,a,b) ui.rect(x,y,a,b,0x1465cf); ui.text(s,x+3,y+3,0xffffff,10) end
    function ui.hit(x,y,a,b,mx,my) return type(mx)=='number' and type(my)=='number' and inside(mx,my,x,y,a,b) end
    function ui.present() assert(w.pending,'Llama primero a ui.begin'); w.canvas=w.pending; w.pending=nil; dirty=true end
    function ui.terminal() w.canvas=nil; w.pending=nil; dirty=true end
    local env={WorldOS=api,WorldTorUI=ui,WorldPay=api.pay,os=osapi,sleep=sleepApp,
        assert=assert,error=error,ipairs=ipairs,pairs=pairs,next=next,pcall=pcall,xpcall=xpcall,select=select,
        tonumber=tonumber,tostring=tostring,type=type,unpack=table.unpack,math=copy(math),string=copy(string),table=copy(table),
        colors=copy(colors),colours=copy(colors),keys=copy(keys),bit32=copy(bit32),print=print,write=write,read=read}
    env.string.dump=nil; env.os.sleep=sleepApp
    -- Compatibility layer: flat, private files only. Never forward arbitrary paths to host fs.
    local function privateName(p)
        assert(type(p)=='string','Ruta invalida'); p=p:gsub('^/+','')
        if p=='' or p=='.' then return '' end
        return key(p)
    end
    env.fs={}
    function env.fs.exists(p) p=privateName(p); return p=='' or data.read(p)~=nil end
    function env.fs.isDir(p) return privateName(p)=='' end
    function env.fs.list(p) assert(privateName(p)=='','No es una carpeta privada'); return data.list() end
    function env.fs.getName(p) return privateName(p) end
    function env.fs.getDir(p) privateName(p); return '' end
    function env.fs.combine(a,b) if privateName(a)=='' then return privateName(b) end; assert(privateName(b)=='','Solo se admiten archivos privados de un nivel'); return privateName(a) end
    function env.fs.getSize(p) p=privateName(p); return p=='' and 0 or #(data.read(p) or '') end
    function env.fs.isReadOnly(p) privateName(p); return false end
    function env.fs.delete(p) data.delete(privateName(p)) end
    function env.fs.copy(a,b) local v=assert(data.read(privateName(a)),'No existe'); assert(not env.fs.exists(b),'El destino existe'); return data.write(privateName(b),v) end
    function env.fs.move(a,b) env.fs.copy(a,b); env.fs.delete(a) end
    function env.fs.open(p,mode)
        p=privateName(p); assert(p~='','Es una carpeta'); mode=mode or 'r'
        assert(mode=='r' or mode=='w' or mode=='a','Solo modos r, w, a')
        local v=mode=='w' and '' or data.read(p); if mode=='r' and v==nil then return nil,'No existe' end
        v=v or ''; local pos,closed=1,false; local h={}
        local function check() assert(not closed,'Archivo cerrado') end
        if mode=='r' then
            function h.readAll() check(); local r=v:sub(pos); pos=#v+1; return r end
            function h.readLine() check(); if pos>#v then return nil end; local e=v:find('\n',pos,true); local r=v:sub(pos,e and e-1 or #v); pos=e and e+1 or #v+1; return r end
            function h.read(n) check(); if pos>#v then return nil end; n=num(n or 1,1,65536); local r=v:sub(pos,pos+math.floor(n)-1); pos=pos+#r; return r end
        else
            function h.write(t) check(); t=tostring(t); assert(#v+#t<=65536,'Maximo 64 KiB'); v=v..t end
            function h.writeLine(t) h.write(tostring(t)..'\n') end
            function h.flush() check(); return data.write(p,v) end
        end
        function h.close() check(); if mode~='r' then data.write(p,v) end; closed=true end
        return h
    end
    env.textutils={}; for _,name in ipairs({'formatTime','serialize','serialise','serializeJSON','serialiseJSON','unserializeJSON','unserialiseJSON'}) do if textutils[name] then env.textutils[name]=textutils[name] end end
    env.require=function(name)
        if name=='WorldOS' then return api elseif name=='WorldTorUI' then return ui elseif name=='WorldPay' then return api.pay end
        error('Modulo no disponible: '..tostring(name),2)
    end
    env.term={}
    for _,name in ipairs({'write','blit','clear','clearLine','getCursorPos','setCursorPos','getCursorBlink','setCursorBlink','getSize','scroll','isColor','isColour','getTextColor','getTextColour','setTextColor','setTextColour','getBackgroundColor','getBackgroundColour','setBackgroundColor','setBackgroundColour','getPaletteColor','getPaletteColour','setPaletteColor','setPaletteColour'}) do
        if w.buffer[name] then env.term[name]=w.buffer[name] end
    end
    env._G=env; env._ENV=env
    return env
end
        local function openApp(item)
            launcher.hidden=true; dirty=true
            if item.meta~='App' and item.meta~='Acceso directo' then
                if item.title=='Configuracion' then focus(settings); return end
                if item.title=='Archivos' or item.title=='Antivirus' or item.title=='Procesos' or item.title=='WorldPay Banking' then nativeOpen(item.title); return end
            end
            if item.path then local ok,p=pcall(svc.explorerFS.check,item.path); if not ok then status='Acceso denegado'; return end; item.path=p end
            local n=0
            for _,p in pairs(pm.processes) do
                n=n+1
                if not p.done and ((item.path and p.path==item.path) or (not item.path and not p.path and p.originalTitle==item.title)) then app=p; focus(p); return end
                if not item.path and not p.path and not p.done then status='Otra app clasica del sistema esta activa'; focus(p); return end
            end
            if n>=pm.limit then status='Limite de procesos: cierra una ventana'; return end
            if item.path then
                local ok,p=pcall(svc.explorerFS.check,item.path)
                if not ok or not fs.exists(p) or fs.isDir(p) then status='Ruta de app no valida'; return end
                item.path=p
            end
            pm.next=pm.next+1
            local w={kind='app',title=item.title,originalTitle=item.title,path=item.path,pid=pm.next,timers={},x=math.max(0,W-appW-18-n*20),y=34+n*14,w=appW,h=appH,hidden=true}
            constrain(w)
            w.buffer=window.create(parent,1,1,cols,rows,false)
            w.co=coroutine.create(function()
                if item.feature then local ok,reason=allowed(item.feature); if not ok then blocked(item.title,reason); return end end
                if w.path then
                    local f=assert(fs.open(w.path,'r')); local source=f.readAll(); f.close()
                    local fn,err=load(source,'@'..w.path,'t',pm.api(w)); assert(fn,err); fn()
                else item.action() end
            end)
            pm.processes[w.pid]=w; app=w; focus(w); status='Abriendo '..clean(item.title); resumeApp(w)
        end
        function pm.finishPayment(approved)
            local p=pm.payment; if not p then return end
            pm.payment=nil; dirty=true
            local ok,msg=false,'Pago cancelado'
            if approved and not p.owner.closed and not p.owner.done then
                local success,a,b=pcall(svc.pay,p.amount,p.destination,p.owner.originalTitle,p.description)
                ok=success and a==true; msg=success and b or 'Error en el servicio de pago'
            end
            resumeApp(p.owner,'__worldos_payment',ok,msg)
        end
        function pm.dispatch(e)
            if e[1]=='__worldos_payment' or e[1]=='__worldos_close' then return end
            local snapshot={}; for _,w in pairs(pm.processes) do snapshot[#snapshot+1]=w end
            for _,w in ipairs(snapshot) do resumeApp(w,table.unpack(e)) end
        end
        local hex='0123456789abcdef'
        local function palette(buf)
            local p={}
            for i=0,15 do
                local r,g,b=buf.getPaletteColor(2^i)
                p[hex:sub(i+1,i+1)]={math.floor(r*255+0.5),math.floor(g*255+0.5),math.floor(b*255+0.5)}
            end
            return p
        end
        local function runs(s,fn)
            local a=1
            while a<=#s do
                local b=a+1; local c=s:sub(a,a)
                while b<=#s and s:sub(b,b)==c do b=b+1 end
                fn(a,b-1,c); a=b
            end
        end
        local function geometry(w)
            local bx,by,acw,ach,scale=w.x+6,w.y+TITLE+4,cw,ch,nil
            if w.restore or full==w then
                local aw,ah=w.w-12,w.h-TITLE-10
                if full==w then aw,ah=W,H end
                scale=math.min(aw/(cols*6),ah/(rows*10))
                acw,ach=6*scale,10*scale
                bx=math.floor((full==w and 0 or w.x)+(full==w and W or w.w)/2-cols*acw/2)
                by=math.floor((full==w and 0 or w.y+TITLE)+(ah-rows*ach)/2)
            end
            return bx,by,acw,ach,scale
        end
        function pm.canvasGeometry(w)
            local x,y,ww,hh=w.x+6,w.y+TITLE+4,w.w-12,w.h-TITLE-10
            if full==w then x,y,ww,hh=0,0,W,H end
            local scale=math.min(ww/320,hh/180)
            return x+(ww-320*scale)/2,y+(hh-180*scale)/2,scale
        end
        local function renderApp(w)
            if w.canvas then
                local x,y,sc=pm.canvasGeometry(w)
                for _,a in ipairs(w.canvas) do
                    if a.kind=='rect' then rect(x+a.x*sc,y+a.y*sc,a.w*sc,a.h*sc,a.c)
                    elseif a.y+a.size*1.6<=180 then
                        local n=math.floor((320-a.x)/(a.size*1.15)); if n>0 then text(a.s:sub(1,n),x+a.x*sc,y+a.y*sc,math.max(6,math.floor(a.size*sc)),a.c,false,'Monospaced') end
                    end
                end
                return
            end
            local bx,by,cw,ch,scale=geometry(w)
            local p=palette(w.buffer)
            for row=1,rows do
                local s,fg,bg=w.buffer.getLine(row)
                local y=by+(row-1)*ch
                runs(bg,function(a,b,c)
                    local x=math.floor(bx+(a-1)*cw); local x2=math.floor(bx+b*cw)
                    rect(x,y,x2-x,math.ceil(y+ch)-math.floor(y),p[c] or C.bg)
                end)
                runs(fg,function(a,b,c)
                    local v=clean(s:sub(a,b)); local first=v:find('%S')
                    if first then terminalText(v:sub(first),math.floor(bx+(a+first-2)*cw),math.floor(y),p[c] or C.white,scale) end
                end)
            end
            if active==w and not w.done and w.buffer.getCursorBlink() then
                local x,y=w.buffer.getCursorPos()
                if x>=1 and x<=cols and y>=1 and y<=rows then rect(bx+(x-1)*cw,by+y*ch-2,math.max(2,math.floor(cw)),2,C.green) end
            end
        end
        local function icon(x,y,kind,title,size)
            size=size or 28
            local col=({Tienda={23,126,205},Archivos={221,157,44},Configuracion={105,125,151},WorldWeb={19,151,167},WorldAI={113,87,203},DevStudio={67,92,145},['WorldPay Banking']={12,132,120}})[title] or (kind=='App' and {39,122,199} or {92,113,165})
            round(x,y,size,size,6,col)
            if title=='Archivos' then
                round(x+5,y+9,size-10,size-14,3,{255,229,140}); rect(x+6,y+6,9,4,{255,229,140})
            elseif title=='Antivirus' then
                rect(x+math.floor(size/2)-2,y+5,4,size-10,C.white); rect(x+5,y+math.floor(size/2)-2,size-10,4,C.white)
            elseif title=='WorldPay Banking' then
                text('$',x+math.floor(size/2)-5,y+math.floor(size/2)-9,16,C.white,true)
            elseif title=='Tienda' then
                round(x+6,y+10,size-12,size-14,2,C.white); rect(x+10,y+5,size-20,5,C.white)
            else
                text(clean(title):sub(1,1):upper(),x+math.floor(size/2)-5,y+math.floor(size/2)-9,16,C.white,true)
            end
        end
        local function logo(x,y,size)
            local r=math.floor(size/2); local cx,cy=x+r,y+r
            for dy=-r+1,r-1 do
                local span=math.floor(math.sqrt(r*r-dy*dy))
                rect(cx-span,cy+dy,span*2+1,1,C.accent)
                local mer=math.floor(span*0.46)
                rect(cx-mer,cy+dy,1,1,C.white); rect(cx+mer,cy+dy,1,1,C.white)
                if dy==0 or dy==math.floor(r/2) or dy==-math.floor(r/2) then rect(cx-span+1,cy+dy,math.max(1,span*2-1),1,C.white) end
            end
        end
        local function pageSize(w) return math.max(1,math.floor((w.h-TITLE-74)/52))*4 end
        local function drawSettings(w)
            local x,y=w.x,w.y+TITLE
            local side=117; local bx=x+side+13; local bw=w.w-side-25
            configHits={}
            local function hit(label,xx,yy,ww,hh,fn,col)
                button(label,xx,yy,ww,hh,col)
                configHits[#configHits+1]={x=xx,y=yy,w=ww,h=hh,fn=fn}
            end
            local function field(label,mask,callback)
                form={label=label,value='',mask=mask,callback=callback}; cfgMessage=''; dirty=true
            end
            local function message(v) cfgMessage=v; dirty=true end
            local function passwordChange()
                local function newPassword()
                    field('Nueva contrasena',true,function(v)
                        if v=='' then message('La contrasena no puede estar vacia'); return end
                        field('Repite la contrasena',true,function(confirm)
                            if v==confirm then svc.setPassword(v); message('Contrasena guardada') else message('Las contrasenas no coinciden') end
                        end)
                    end)
                end
                local old=svc.getPassword()
                if old then field('Contrasena actual',true,function(v) if v==old then newPassword() else message('Contrasena incorrecta') end end) else newPassword() end
            end
            rect(x,y,side,w.h-TITLE,C.frame)
            for i,tab in ipairs({'Sistema','Pantalla','Personalizar','Seguridad','Registros'}) do
                hit(tab,x+6,y+9+(i-1)*32,side-12,28,function() w.tab=tab; w.page=1; form=nil; cfgMessage=''; dirty=true end,w.tab==tab and C.accent or C.frame)
            end
            text(w.tab,bx,y+10,19,C.ink,true)
            local top=y+40
            local function row(label,desc,action,fn,i)
                local yy=top+(i-1)*43
                round(bx,yy,bw,40,5,C.card)
                text(short(label,math.max(9,math.floor((bw-112)/7))),bx+7,yy+5,12,C.ink,true)
                if desc then text(short(desc,math.max(9,math.floor((bw-112)/6))),bx+7,yy+21,10,C.muted) end
                if action then hit(action,bx+bw-100,yy+7,93,26,fn,C.panel) end
            end
            if form then
                text(form.label,bx,top,13,C.ink,true)
                round(bx,top+23,bw,31,5,C.card)
                text(short(form.mask and string.rep('*',#form.value) or form.value,math.floor((bw-14)/7)),bx+7,top+31,13,C.ink)
                hit('Aceptar',bx,top+65,91,27,function() local f=form; form=nil; f.callback(f.value); dirty=true end,C.accent)
                hit('Cancelar',bx+98,top+65,90,27,function() form=nil; dirty=true end)
            elseif w.tab=='Sistema' then
                row('Nombre del equipo',os.getComputerLabel() or 'Sin nombre','Cambiar',function() field('Nombre del equipo',false,function(v) if v~='' then os.setComputerLabel(v); svc.log('Nombre cambiado: '..v,'CONFIG'); message('Nombre actualizado') end end) end,1)
                row('WorldOS '..version,'ID '..os.getComputerID()..' | Desktop','Acerca de',function() focus(about) end,2)
                row('Notificaciones',svc.notify() and 'Activadas' or 'Desactivadas',svc.notify() and 'Desactivar' or 'Activar',function() svc.notify(not svc.notify()); dirty=true end,3)
                row('Actualizaciones','Usa el canal de WorldOS 2','Detalles',function() field('Canal antiguo: escribe SI para abrir',false,function(v) if v:upper()=='SI' then openApp({title='Actualizar sistema',meta='Sistema',action=svc.update}) else message('Actualizacion cancelada') end end) end,4)
            elseif w.tab=='Pantalla' then
                row('Resolucion',W..' x '..H,nil,nil,1)
                row('Maximizar apps','Ocupa el area del escritorio','Aplicar',function() if app then focus(app); if not app.restore then maximize(app) end else message('Abre una aplicacion primero') end end,2)
                row('Pantalla completa','F11 para entrar o salir','Aplicar',function() if app then fullScreen(app) else message('Abre una aplicacion primero') end end,3)
                row('Arrastre','Manten pulsada la barra superior',nil,nil,4)
            elseif w.tab=='Personalizar' then
                local cfg=svc.getDesktop()
                row('Tema de aplicaciones',svc.theme(),'Cambiar',function() w.page=2; dirty=true end,1)
                row('Fondo del escritorio',cfg.bg or 'lightGray','Cambiar',function() field('Color CraftOS (ej. blue)',false,function(v) if colors[v] then cfg.bg=v; svc.saveDesktop(cfg); message('Fondo guardado') else message('Color no valido') end end) end,2)
                row('Accesos directos',#(cfg.shortcuts or {})..' guardados','Agregar',function() field('Nombre del acceso',false,function(n) if n~='' then field('Comando',false,function(cmd) if cmd~='' then cfg.shortcuts=cfg.shortcuts or {}; table.insert(cfg.shortcuts,{name=n,cmd=cmd}); svc.saveDesktop(cfg); refreshDesktop(); message('Acceso creado') end end) end end) end,3)
                row('Eliminar acceso','Indica el numero de la lista','Gestionar',function() w.page=3; dirty=true end,4)
                if w.page==2 or w.page==3 then
                    configHits={}; rect(bx,top,bw,math.min(175,w.h-TITLE-45),C.panel)
                    if w.page==2 then for i,t in ipairs({'claro','oscuro','matrix','ocean'}) do hit(t,bx+5,top+(i-1)*31,120,27,function() svc.setTheme(t); w.page=1; dirty=true end) end
                    else
                        local count=#(cfg.shortcuts or {})
                        local maxPage=math.max(1,math.ceil(count/3)); w.shortPage=clamp(w.shortPage or 1,1,maxPage)
                        for i=1,3 do
                            local n=(w.shortPage-1)*3+i; local shortcut=cfg.shortcuts[n]
                            if shortcut then hit(short(shortcut.name,22),bx+5,top+(i-1)*31,bw-10,27,function()
                                field('Eliminar '..short(shortcut.name,20)..'? Escribe SI',false,function(v)
                                    if v:upper()=='SI' then table.remove(cfg.shortcuts,n); svc.saveDesktop(cfg); refreshDesktop(); message('Acceso eliminado') end
                                end)
                            end) end
                        end
                        if maxPage>1 then
                            hit('<',bx+5,top+96,30,25,function() w.shortPage=math.max(1,w.shortPage-1); dirty=true end)
                            hit('>',bx+40,top+96,30,25,function() w.shortPage=math.min(maxPage,w.shortPage+1); dirty=true end)
                            text(w.shortPage..' / '..maxPage,bx+80,top+103,11,C.muted)
                        end
                        if #(cfg.shortcuts or {})==0 then text('Sin accesos',bx+5,top+7,12,C.muted) end
                    end
                    hit('Volver',bx,top+132,80,25,function() w.page=1; dirty=true end)
                    -- Restore navigation hitboxes (only this page receives content clicks).
                    for i,tab in ipairs({'Sistema','Pantalla','Personalizar','Seguridad','Registros'}) do configHits[#configHits+1]={x=x+6,y=y+9+(i-1)*32,w=side-12,h=28,fn=function() w.tab=tab; w.page=1; form=nil; cfgMessage=''; dirty=true end} end
                end
            elseif w.tab=='Seguridad' then
                local has=svc.getPassword()~=nil
                row('Inicio de sesion',has and 'Contrasena activa' or 'Sin contrasena',has and 'Cambiar' or 'Agregar',passwordChange,1)
                if has then row('Quitar contrasena','Se pedira la actual','Eliminar',function() field('Contrasena actual',true,function(v) if v==svc.getPassword() then svc.setPassword(''); message('Contrasena eliminada') else message('Contrasena incorrecta') end end) end,2) end
                row('Proteccion local','Se aplica al siguiente arranque',nil,nil,3)
            else
                local path='/world_data/logs/system.log'
                if w.page==2 then
                    local lines={}; if fs.exists(path) then local f=fs.open(path,'r'); if f then while true do local l=f.readLine(); if not l then break end; lines[#lines+1]=l; if #lines>8 then table.remove(lines,1) end end; f.close() end end
                    for i,l in ipairs(lines) do text(short(l,math.floor(bw/6)),bx,top+(i-1)*14,10,C.muted) end
                    hit('Volver',bx,top+122,80,25,function() w.page=1; dirty=true end)
                else
                    row('Registro del sistema',fs.exists(path) and 'Disponible' or 'Vacio','Ver',function() w.page=2; dirty=true end,1)
                    row('Limpiar registros','Requiere confirmacion','Limpiar',function() field('Escribe SI para borrar los logs',false,function(v) if v:upper()=='SI' then if fs.exists(path) then fs.delete(path) end; message('Registros eliminados') end end) end,2)
                end
            end
            if cfgMessage~='' then text(short(cfgMessage,math.floor(bw/6)),bx,w.y+w.h-16,10,C.muted) end
        end
        -- Native DirectGPU applications. All file operations are local and explicit.
        local function nativeBounds(w)
            if full==w then return 0,0,W,H end
            return w.x,w.y+TITLE,w.w,w.h-TITLE
        end
        local function nativeHit(w,x,y)
            local modal=w.kind=='bank' and ((form and form.owner==w) or w.confirm)
            if form and form.owner==w and not modal then return end
            for _,hit in ipairs((modal and w.modalHits or w.hits) or {}) do
                if inside(x,y,hit.x,hit.y,hit.w,hit.h) then hit.fn(); dirty=true; return end
            end
        end
        local function nativeForm(w,label,fn,value)
            form={owner=w,label=label,value=value or '',callback=fn,mask=false}; dirty=true
        end
        local fileFS=assert(svc.explorerFS,"Missing file access policy")
        local function fileList(w)
            local ok,list=pcall(fileFS.list,w.path)
            w.entries={}; if not ok then w.msg=tostring(list); return end
            for _,name in ipairs(list) do
                local p=fileFS.combine(w.path,name)
                if not w.query or name:lower():find(w.query:lower(),1,true) then
                    w.entries[#w.entries+1]={name=name,path=p,dir=fileFS.isDir(p)}
                end
            end
            table.sort(w.entries,function(a,b) if a.dir~=b.dir then return a.dir end return a.name:lower()<b.name:lower() end)
            if w.sel and (fileFS.protected(w.sel) or not fileFS.exists(w.sel)) then w.sel=nil end
            if w.preview and fileFS.protected(w.preview.path) then w.preview=nil end
        end
        local function fileNav(w,p)
            local ok,canonical=pcall(fileFS.check,p)
            if not ok then w.msg=tostring(canonical); dirty=true; return end
            p=canonical
            if fileFS.exists(p) and fileFS.isDir(p) then w.path=p; w.offset=0; w.sel=nil; w.query=nil; w.preview=nil; w.msg=''; fileList(w)
            else w.msg='Carpeta no disponible' end; dirty=true
        end
        local function fileOp(w,fn,msg)
            local ok,err=pcall(fn); w.msg=ok and msg or tostring(err)
            if ok then svc.log(msg,'FILE') end; fileList(w); dirty=true
        end
        local function fileTarget(w,v)
            v=v:gsub('\\','/')
            if v:sub(1,1)=='/' then return fileFS.normalize(v) end
            return fileFS.normalize(w.path..'/'..v)
        end
        local function filePreview(w,p)
            local ok,result=pcall(function()
                local f=assert(fileFS.open(p,'r'),'No se puede abrir'); local lines={}
                for i=1,200 do local l=f.readLine(); if not l then break end; lines[#lines+1]=l end
                f.close(); return lines
            end)
            if ok then w.preview={path=p,lines=result,offset=0}; w.msg='Vista previa (hasta 200 lineas)' else w.msg=tostring(result) end
            dirty=true
        end
        local function scanStart(w)
            w.scanFiles={}; for _,name in ipairs(fs.list('/apps')) do local p=fs.combine('/apps',name); if not fs.isDir(p) then w.scanFiles[#w.scanFiles+1]=p end end
            w.results={}; w.checked=0; w.flags=0; w.errors=0; w.offset=0; w.scanning=true; w.msg='Analizando aplicaciones...'; dirty=true
        end
        local function scanStep(w)
            if not w.scanning then return end
            local p=w.scanFiles[w.checked+1]
            if not p then w.scanning=false; w.msg='Analisis finalizado'; svc.log('Escaneo completado: '..w.flags..' archivos con alertas; '..w.errors..' errores','SECURITY'); dirty=true; return end
            local ok,issues=pcall(function()
                local f=assert(fs.open(p,'r'),'No se puede leer'); local s=f.readAll() or ''; f.close(); local found={}
                for _,rule in ipairs({{'fs.delete','Borrado de archivos'},{'os.shutdown','Apagado'},{'os.reboot','Reinicio'},{'http.post','Conexion externa'},{'while true do end','Posible bucle infinito'}}) do if s:find(rule[1],1,true) then found[#found+1]=rule[2] end end
                return found
            end)
            w.checked=w.checked+1
            if not ok then w.errors=w.errors+1; w.results[#w.results+1]={name=fs.getName(p),label='No analizado',detail=tostring(issues),color=C.muted}
            elseif #issues>0 then w.flags=w.flags+1; w.results[#w.results+1]={name=fs.getName(p),label='Revisar',detail=table.concat(issues,', '),color=C.red}; svc.log('Alerta heuristica en: '..p,'SECURITY')
            else w.results[#w.results+1]={name=fs.getName(p),label='Sin alertas',detail='',color=C.green} end
            dirty=true
        end
        -- WorldBank: native window, using the trusted core's existing WorldPay services.
        pm.bank={}
        function pm.bank.reset(w)
            w.unlocked=false; w.bankPage='Resumen'; w.bankMsg=''; w.bankBad=false
            w.remote=nil; w.pending=nil; w.confirm=nil; w.history=nil; w.historyOffset=0; w.attempts=w.attempts or 0; w.shown=nil; w.actual=nil; w.nextRefresh=nil
            if form and form.owner==w then form=nil end
        end
        function pm.bank.message(w,msg,bad)
            w.bankMsg=tostring(msg or ''); w.bankBad=bad==true; dirty=true
        end
        function pm.bank.field(w,label,mask,callback)
            w.modalHits={}
            form={owner=w,label=label,value='',mask=mask,callback=function(value)
                local ok,err=pcall(callback,value)
                if not ok then pm.bank.message(w,'No se pudo completar la operacion',true) end
                dirty=true
            end}; dirty=true
        end
        function pm.bank.newPin(w)
            pm.bank.field(w,'Nuevo PIN (4-6 digitos)',true,function(a)
                if not a:match('^%d%d%d%d%d?%d?$') then pm.bank.message(w,'El PIN debe tener 4 a 6 digitos',true); return end
                pm.bank.field(w,'Repite el nuevo PIN',true,function(b)
                    if a~=b then pm.bank.message(w,'Los PIN no coinciden',true); return end
                    svc.bank.setPin(a); w.unlocked=true; w.attempts=0; pm.bank.message(w,'PIN guardado correctamente')
                end)
            end)
        end
        function pm.bank.login(w)
            if w.lockUntil and os.clock()<w.lockUntil then return end
            if not svc.bank.getPin() then pm.bank.newPin(w); return end
            pm.bank.field(w,'PIN de WorldPay',true,function(v)
                if svc.bank.getPin()==svc.bank.normalize(v) then
                    w.unlocked=true; w.attempts=0; w.bankPage='Resumen'; w.bankMsg=''; w.bankBad=false; w.shown=nil; w.actual=nil; w.nextRefresh=nil
                else
                    w.attempts=(w.attempts or 0)+1
                    if w.attempts>=3 then w.lockUntil=os.clock()+10; w.attempts=0 end
                    pm.bank.message(w,w.lockUntil and 'Demasiados intentos. Espera 10 segundos.' or 'PIN incorrecto',true)
                end
            end)
        end
        function pm.bank.history(w)
            local ok,result=pcall(svc.bank.history)
            w.history=ok and result or {}; w.historyOffset=0
        end
        function pm.bank.request(w,action,payload,remote)
            if w.pending then pm.bank.message(w,'Hay una solicitud en curso',true); return end
            remote=remote or w.remote
            if not remote or not rednet.isOpen() then pm.bank.message(w,'Modem no disponible',true); return end
            local request=payload or {}; request.action=action; request.pin=remote.pin
            local ok,sent=pcall(rednet.send,remote.id,request,'WORLDOS_WORLDPAY')
            if not ok or not sent then pm.bank.message(w,'No se pudo enviar la solicitud',true); return end
            w.pending={action=action,remote=remote,deadline=os.clock()+4}; pm.bank.message(w,'Conectando con la cuenta remota...')
        end
        function pm.bank.response(e)
            local w=nativeWindows['WorldPay Banking']; local p=w and w.pending
            if not p or e[4]~='WORLDOS_WORLDPAY' or e[2]~=p.remote.id or type(e[3])~='table' then return end
            local r=e[3]; w.pending=nil
            if not r.ok then pm.bank.message(w,r.error or 'Operacion remota rechazada',true); return end
            if type(r.balance)~='number' or r.balance~=r.balance or math.abs(r.balance)==math.huge then pm.bank.message(w,'Respuesta remota no valida',true); return end
            w.remote=p.remote; w.remote.balance=r.balance; w.bankPage='Remoto'
            pm.bank.message(w,p.action=='TRANSFER' and 'Envio remoto aceptado; entrega no verificada' or 'Cuenta remota actualizada')
        end
        function pm.bank.connect(w)
            pm.bank.field(w,'ID del equipo remoto',false,function(v)
                local n=tonumber(v)
                if not n or n<0 or n%1~=0 or n>2147483647 or n==os.getComputerID() then pm.bank.message(w,'ID no valido',true); return end
                pm.bank.field(w,'PIN de la cuenta remota',true,function(pin)
                    if pin=='' then return end
                    pm.bank.request(w,'BALANCE',{}, {id=n,pin=svc.bank.normalize(pin)})
                end)
            end)
        end
        function pm.bank.transfer(w,remote)
            if w.pending then return end
            pm.bank.field(w,'ID del destinatario',false,function(v)
                local dest=tonumber(v); local source=remote and w.remote and w.remote.id or os.getComputerID()
                if not dest or dest<0 or dest%1~=0 or dest>2147483647 or dest==source then pm.bank.message(w,'Destinatario no valido',true); return end
                pm.bank.field(w,'Importe a enviar',false,function(a)
                    local amount=tonumber((a:gsub(',','.')))
                    if not amount or amount~=amount or amount<0.01 or amount>100000000 then pm.bank.message(w,'Importe no valido',true); return end
                    amount=math.floor(amount*100+0.5)/100
                    w.modalHits={}; w.confirm={label='Enviar $'..string.format('%.2f',amount)..' a ID #'..dest,fn=function()
                        if remote then pm.bank.request(w,'TRANSFER',{dest=dest,amount=amount})
                        else local ok,msg=svc.pay(amount,dest,'WorldBank','Transferencia manual'); pm.bank.message(w,msg,not ok); if ok then pm.bank.history(w) end end
                    end}; dirty=true
                end)
            end)
        end
        function pm.bank.tick(w)
            if w.pending and os.clock()>=w.pending.deadline then w.pending=nil; pm.bank.message(w,'Sin respuesta. Verifica antes de repetir.',true) end
            if w.lockUntil and os.clock()>=w.lockUntil then w.lockUntil=nil; w.bankMsg=''; dirty=true end
            if not w.unlocked or w.hidden then return end
            if not w.nextRefresh or os.clock()>=w.nextRefresh then
                w.nextRefresh=os.clock()+0.5
                local value=balance()
                if value~=w.actual then w.actual=value; if w.bankPage=='Movimientos' then pm.bank.history(w) end; dirty=true end
            end
            if w.bankPage=='Resumen' then
                local a=w.actual or balance()
                if w.shown==nil then w.shown=a end
                if w.shown~=a then
                    local diff=a-w.shown; w.shown=math.abs(diff)<0.03 and a or w.shown+diff*0.45; dirty=true
                end
            end
        end
        function pm.bank.draw(w)
            local x,y,ww,hh=nativeBounds(w); w.hits={}; w.modalHits={}
            local navy={19,42,68}; local teal={12,132,120}; local light={230,244,242}; local pale={164,225,214}
            local function label(s,a,b,n,col,bold) text(short(s,math.max(4,n)),a,b,11,col or C.ink,bold) end
            local function hit(s,a,b,c,d,fn,col,modal)
                button(s,a,b,c,d,col); local list=modal and w.modalHits or w.hits; list[#list+1]={x=a,y=b,w=c,h=d,fn=fn}
            end
            local bx=x+12; local bw=ww-24
            rect(x,y,ww,hh,C.panel)
            round(bx,y+9,29,28,6,teal); text('$',bx+8,y+12,17,C.white,true)
            text('WorldBank',bx+37,y+7,20,C.ink,true); label('WorldPay | Banca personal',bx+38,y+30,38,C.muted)
            if not w.unlocked then
                local a=bx+math.floor((bw-270)/2); local b=y+53
                round(a,b,270,math.min(139,hh-77),8,C.card)
                text(svc.bank.getPin() and 'Acceso seguro' or 'Configura tu cuenta',a+15,b+12,18,C.ink,true)
                label('Protege tus fondos con un PIN personal.',a+15,b+39,39,C.muted)
                hit(w.lockUntil and 'Espera...' or (svc.bank.getPin() and 'Desbloquear' or 'Crear PIN'),a+15,b+65,240,29,function() pm.bank.login(w) end,C.accent)
            else
                hit('Bloquear',x+ww-91,y+10,79,25,function() if not w.pending then pm.bank.reset(w) else pm.bank.message(w,'Espera a que termine la solicitud',true) end end)
                local tabs={'Resumen','Movimientos','Tarjetas','Seguridad','Remoto'}; local tw=math.floor((bw-16)/5)
                for i,t in ipairs(tabs) do
                    hit(t,bx+(i-1)*(tw+4),y+47,tw,24,function() w.bankPage=t; w.bankMsg=''; w.bankBad=false; if t=='Movimientos' then pm.bank.history(w) end end,w.bankPage==t and C.accent or C.card)
                end
                local top=y+80; local bottom=y+hh-22; local page=w.bankPage
                if page=='Resumen' then
                    local balW=math.floor(bw*0.59); local right=bx+balW+9; local rightW=bw-balW-9
                    round(bx,top,balW,math.min(100,bottom-top-4),8,navy)
                    rect(bx+9,top+10,3,12,teal); label('SALDO DISPONIBLE',bx+17,top+10,30,pale,true)
                    local amount=string.format('$ %.2f',w.shown or balance()); text(short(amount,22),bx+13,top+32,#amount>16 and 17 or 26,C.white,true)
                    label('Cuenta #'..os.getComputerID(),bx+13,top+72,30,pale)
                    round(right,top,rightW,math.min(100,bottom-top-4),8,light)
                    label('OPERACIONES',right+8,top+9,25,teal,true)
                    hit('Enviar dinero',right+8,top+29,rightW-16,27,function() pm.bank.transfer(w,false) end,C.accent)
                    hit('Recibir / Mi ID',right+8,top+61,rightW-16,25,function() pm.bank.message(w,'Comparte tu ID #'..os.getComputerID()..' para recibir fondos') end)
                    if bottom-top>=129 then
                        label(rednet.isOpen() and 'Red WorldPay conectada' or 'Sin conexion de modem',bx+3,top+110,50,rednet.isOpen() and teal or C.muted)
                        label('Moneda virtual',right+8,top+110,25,C.muted)
                    end
                elseif page=='Movimientos' then
                    if not w.history then pm.bank.history(w) end
                    local list=w.history or {}; local per=math.max(1,math.floor((bottom-top-27)/29)); w.historyOffset=clamp(w.historyOffset or 0,0,math.max(0,#list-per))
                    for i=1,per do local entry=list[w.historyOffset+i]; if entry then
                        local yy=top+(i-1)*29; round(bx,yy,bw,27,4,C.card)
                        local incoming=entry:find('recibido',1,true) or entry:find('canjeada',1,true)
                        rect(bx+5,yy+5,3,17,incoming and teal or C.accent)
                        label(entry:match('%[TRANSACTION%]%s*(.*)') or entry,bx+13,yy+2,math.floor((bw-20)/6),C.ink,true)
                        label(entry:match('^(.-)%s*%[TRANSACTION%]') or '',bx+13,yy+14,math.floor((bw-20)/6),C.muted)
                    end end
                    if #list==0 then label('Aun no hay movimientos registrados.',bx,top+8,65,C.muted) end
                    hit('<',bx,bottom-24,28,22,function() w.historyOffset=math.max(0,w.historyOffset-per) end)
                    hit('>',bx+33,bottom-24,28,22,function() w.historyOffset=math.min(math.max(0,#list-per),w.historyOffset+per) end)
                    label(#list..' movimientos',bx+70,bottom-19,30,C.muted)
                    hit('Actualizar',bx+bw-86,bottom-24,86,22,function() pm.bank.history(w) end)
                elseif page=='Tarjetas' then
                    round(bx,top,math.floor(bw*0.48),94,8,navy); text('WorldCard',bx+13,top+12,19,C.white,true)
                    label('TARJETA REGALO',bx+13,top+40,30,pale,true); rect(bx+13,top+62,22,16,pale)
                    local right=bx+math.floor(bw*0.48)+13; label('Inserta una WorldCard en la disquetera.',right,top+8,math.floor((bx+bw-right)/6),C.muted)
                    hit('Canjear tarjeta',right,top+37,bx+bw-right,28,function()
                        w.modalHits={}; w.confirm={label='Canjear la tarjeta del disco insertado?',fn=function() local ok,msg=svc.bank.redeem(); pm.bank.message(w,msg,not ok); if ok then pm.bank.history(w) end end}
                    end,C.accent)
                elseif page=='Seguridad' then
                    round(bx,top,bw,46,5,C.card); label('PIN de la cuenta',bx+9,top+6,40,C.ink,true); label('Requerido al abrir WorldBank',bx+9,top+22,44,C.muted)
                    hit('Cambiar',bx+bw-91,top+9,81,27,function() pm.bank.field(w,'PIN actual',true,function(v) if svc.bank.normalize(v)==svc.bank.getPin() then pm.bank.newPin(w) else pm.bank.message(w,'PIN incorrecto',true) end end) end)
                    round(bx,top+52,bw,48,5,C.card); label('Acceso remoto: activo',bx+9,top+58,45,C.ink,true); label('Requiere equipo encendido, modem, ID y PIN.',bx+9,top+75,math.floor((bw-16)/6),C.muted)
                else
                    if w.remote then
                        round(bx,top,bw,67,7,navy); label('CUENTA REMOTA #'..w.remote.id,bx+12,top+8,46,pale,true); text('$ '..string.format('%.2f',w.remote.balance),bx+12,top+27,23,C.white,true)
                        hit('Enviar',bx,top+74,100,26,function() pm.bank.transfer(w,true) end,C.accent)
                        hit('Actualizar',bx+107,top+74,95,26,function() pm.bank.request(w,'BALANCE') end)
                        hit('Desconectar',bx+209,top+74,104,26,function() if not w.pending then w.remote=nil; pm.bank.message(w,'Sesion remota cerrada') end end)
                    else
                        label('Consulta o gestiona otra cuenta WorldPay.',bx,top+4,70,C.ink,true)
                        label('Necesitaras su ID y su PIN. La red debe estar activa.',bx,top+25,75,C.muted)
                        hit('Conectar cuenta',bx,top+49,150,30,function() pm.bank.connect(w) end,C.accent)
                    end
                end
            end
            label(w.bankMsg~='' and w.bankMsg or 'WorldPay | Operaciones con moneda virtual',bx,y+hh-18,math.floor(bw/6),w.bankBad and C.red or C.muted)
            if (form and form.owner==w) or w.confirm then
                local a=x+math.floor((ww-340)/2); local b=y+math.floor((hh-114)/2)
                round(a,b,340,114,8,C.shadow); round(a+2,b+2,336,110,8,C.panel)
                if w.confirm then
                    label(w.confirm.label,a+12,b+14,51,C.ink,true); label('Confirma la operacion antes de continuar.',a+12,b+36,51,C.muted)
                else
                    label(form.label,a+12,b+10,51,C.ink,true); round(a+12,b+29,316,30,4,C.card)
                    label((form.mask and string.rep('*',math.min(48,#form.value)) or form.value:sub(-48))..'_',a+19,b+38,50,C.ink)
                end
                hit('Cancelar',a+12,b+76,108,27,function() form=nil; w.confirm=nil end,C.card,true)
                hit('Confirmar',a+215,b+76,112,27,function()
                    if w.confirm then local f=w.confirm.fn; w.confirm=nil; local ok=pcall(f); if not ok then pm.bank.message(w,'Error de operacion',true) end
                    elseif form and form.owner==w then local f=form; form=nil; f.callback(f.value) end
                end,C.accent,true)
            end
        end
        local function drawNative(w)
            if w.kind=='bank' then pm.bank.draw(w); return end
            local x,y,ww,hh=nativeBounds(w); w.hits={}
            local function hit(label,a,b,c,d,fn,col)
                button(label,a,b,c,d,col); w.hits[#w.hits+1]={x=a,y=b,w=c,h=d,fn=fn}
            end
            local function line(s,a,b,n,col,bold) text(short(s,math.max(4,n)),a,b,11,col or C.ink,bold) end
            local bx=x+12; local bw=ww-24; local maxChars=math.floor(bw/6)
            rect(x,y,ww,hh,C.panel)
            if w.kind=='files' then
                text('Explorador de archivos',bx,y+8,18,C.ink,true)
                hit('Raiz',bx,y+34,48,24,function() fileNav(w,'') end)
                hit('Subir',bx+53,y+34,52,24,function() fileNav(w,fileFS.getDir(w.path)) end)
                hit('Ruta',bx+110,y+34,53,24,function() nativeForm(w,'Ir a una carpeta',function(v) fileNav(w,v) end,w.path) end)
                hit('Buscar',bx+168,y+34,65,24,function() nativeForm(w,'Buscar en esta carpeta (vacio = todos)',function(v) w.query=v~='' and v or nil; w.offset=0; fileList(w) end,w.query) end)
                hit('Nueva',bx+238,y+34,63,24,function() nativeForm(w,'Nombre de carpeta',function(v) if v~='' then fileOp(w,function() fileFS.makeDir(fileTarget(w,v)) end,'Carpeta creada') end end) end)
                hit('Actualizar',bx+306,y+34,80,24,function() fileList(w) end)
                line('/'..w.path..(w.query and '  |  Buscar: '..w.query or ''),bx,y+65,maxChars,C.muted)
                local listY=y+84; local listH=math.max(18,hh-151); local per=math.max(1,math.floor(listH/20)); w.per=per
                if w.preview then
                    local pv=w.preview; line('Vista previa: '..fileFS.getName(pv.path),bx,listY,maxChars,C.ink,true)
                    for i=1,per-1 do local l=pv.lines[pv.offset+i]; if l then line(l,bx,listY+i*20,maxChars,C.muted) end end
                    hit('Volver',bx,y+hh-60,66,24,function() w.preview=nil; w.msg='' end)
                    hit('Editar',bx+71,y+hh-60,62,24,function() local p=pv.path; openApp({title='Editar '..fileFS.getName(p),meta='App',action=function() shell.run('edit','/'..fileFS.check(p)) end}) end)
                    hit('Ejecutar',bx+138,y+hh-60,72,24,function() local p=pv.path; nativeForm(w,'Escribe SI para ejecutar',function(v) if v:upper()=='SI' then openApp({title=fileFS.getName(p),meta='App',path='/'..fileFS.check(p)}) end end) end)
                else
                    w.offset=clamp(w.offset,0,math.max(0,#w.entries-per))
                    for i=1,per do
                        local a=w.entries[w.offset+i]; if a then
                            local yy=listY+(i-1)*20; round(bx,yy,bw,19,3,w.sel==a.path and C.card or C.panel)
                            rect(bx+4,yy+5,12,10,a.dir and {221,157,44} or C.accent); if a.dir then rect(bx+5,yy+3,6,3,{221,157,44}) end
                            line(a.name,bx+23,yy+3,math.floor((bw-115)/6),C.ink,w.sel==a.path)
                            local okSize,size=pcall(fileFS.getSize,a.path); line(a.dir and 'Carpeta' or (okSize and tostring(size)..' B' or '--'),bx+bw-80,yy+3,13,C.muted)
                            w.hits[#w.hits+1]={x=bx,y=yy,w=bw,h=19,fn=function()
                                if w.sel==a.path then if a.dir then fileNav(w,a.path) else filePreview(w,a.path) end else w.sel=a.path end
                            end}
                        end
                    end
                    if #w.entries==0 then line('No hay elementos',bx,listY,maxChars,C.muted) end
                    local function selected(fn) return function() if w.sel and fileFS.protected(w.sel) then w.msg=fileFS.denied; w.sel=nil elseif w.sel and fileFS.exists(w.sel) then fn(w.sel) else w.msg='Selecciona un elemento' end end end
                    hit('Abrir',bx,y+hh-60,49,24,selected(function(p) if fileFS.isDir(p) then fileNav(w,p) else filePreview(w,p) end end))
                    hit('Copiar',bx+53,y+hh-60,57,24,selected(function(p) nativeForm(w,'Destino de la copia',function(v) if v~='' then fileOp(w,function() fileFS.copy(p,fileTarget(w,v)) end,'Archivo copiado') end end) end))
                    hit('Renombrar',bx+114,y+hh-60,79,24,selected(function(p) nativeForm(w,'Nuevo nombre o ruta',function(v) if v~='' then fileOp(w,function() fileFS.move(p,fileTarget(w,v)); w.sel=nil end,'Elemento renombrado') end end,fileFS.getName(p)) end))
                    hit('Eliminar',bx+197,y+hh-60,65,24,selected(function(p) nativeForm(w,'Escribe SI para eliminar '..fileFS.getName(p),function(v) if v:upper()=='SI' then fileOp(w,function() fileFS.delete(p); w.sel=nil end,'Elemento eliminado') end end) end))
                    hit('Info',bx+266,y+hh-60,48,24,selected(function(p) w.msg=(fileFS.isDir(p) and 'Carpeta' or fileFS.getSize(p)..' bytes')..(fileFS.isReadOnly(p) and ' | Solo lectura' or ' | Escritura permitida') end))
                end
                hit('<',x+ww-70,y+hh-60,24,24,function() if w.preview then w.preview.offset=math.max(0,w.preview.offset-per+1) else w.offset=math.max(0,w.offset-per) end end)
                hit('>',x+ww-42,y+hh-60,24,24,function() if w.preview then w.preview.offset=math.min(math.max(0,#w.preview.lines-per+1),w.preview.offset+per-1) else w.offset=math.min(math.max(0,#w.entries-per),w.offset+per) end end)
                line(w.msg~='' and w.msg or 'Selecciona un archivo; pulsa de nuevo para abrir.',bx,y+hh-23,maxChars,C.muted)
            else
                text('WorldGuard',bx,y+9,20,C.ink,true); line('Proteccion y analisis de aplicaciones',bx,y+34,maxChars,C.muted)
                local cardW=math.floor((bw-12)/3)
                for i,a in ipairs({{'Analizados',w.checked or 0,C.accent},{'Con alertas',w.flags or 0,C.red},{'No analizados',w.errors or 0,C.muted}}) do
                    local xx=bx+(i-1)*(cardW+6); round(xx,y+54,cardW,48,5,C.card); line(a[1],xx+7,y+60,math.floor(cardW/6),C.muted); text(tostring(a[2]),xx+7,y+76,18,a[3],true)
                end
                hit(w.scanning and 'Detener' or 'Analizar apps',bx,y+109,110,25,function() if w.scanning then w.scanning=false; w.msg='Analisis detenido' else scanStart(w) end end,C.accent)
                local barX=bx+122; local barW=bw-122; round(barX,y+113,barW,14,4,C.card)
                if w.scanFiles and #w.scanFiles>0 then rect(barX,y+113,barW*math.min(1,w.checked/#w.scanFiles),14,C.accent) end
                local listY=y+143; local per=math.max(1,math.floor((hh-185)/31)); w.per=per
                w.offset=clamp(w.offset,0,math.max(0,#w.results-per))
                for i=1,per do local a=w.results[w.offset+i]; if a then local yy=listY+(i-1)*31; round(bx,yy,bw,29,4,C.card); line(a.name,bx+6,yy+2,math.floor((bw-100)/6),C.ink,true); line(a.label,bx+bw-88,yy+2,14,a.color); line(a.detail,bx+6,yy+15,maxChars-2,C.muted) end end
                if #w.results==0 then line('Sin resultados. Inicia un analisis de /apps.',bx,listY,maxChars,C.muted) end
                hit('<',x+ww-70,y+hh-31,24,23,function() w.offset=math.max(0,w.offset-per) end)
                hit('>',x+ww-42,y+hh-31,24,23,function() w.offset=math.min(math.max(0,#w.results-per),w.offset+per) end)
                line(w.msg or 'Analisis heuristico: no garantiza que un archivo sea seguro.',bx,y+hh-23,math.floor((bw-75)/6),C.muted)
            end
            if form and form.owner==w then
                local a,b=x+math.floor((ww-340)/2),y+math.floor((hh-105)/2)
                round(a,b,340,105,8,C.shadow); round(a+2,b,336,101,8,C.panel)
                line(form.label,a+10,b+10,51,C.ink,true); round(a+10,b+30,320,30,4,C.card)
                line(form.value:sub(-50)..'_',a+17,b+39,51,C.ink)
                line('ENTER: confirmar  |  ESC: cancelar',a+10,b+75,51,C.muted)
            end
        end
        nativeOpen=function(title)
            local w=nativeWindows[title]
            if not w then
                if title=='WorldPay Banking' then
                    w={kind='bank',title='WorldBank | WorldPay',x=12,y=8,w=math.min(604,W-24),h=math.min(310,H-TASK-10),hidden=true}; pm.bank.reset(w)
                else w={kind=title=='Procesos' and 'tasks' or (title=='Archivos' and 'files' or 'guard'),title=title=='Procesos' and 'Administrador de tareas' or (title=='Archivos' and 'Archivos' or 'WorldGuard'),x=20,y=18,w=math.min(580,W-24),h=math.min(306,H-TASK-8),hidden=true,path='',entries={},offset=0,msg='',results={}} end
                constrain(w); nativeWindows[title]=w
            end
            if w.kind=='files' then fileList(w) end
            focus(w)
        end
        function pm.drawTasks(w)
            w.hits={}; local x,y=w.x+12,w.y+TITLE+8
            text('Procesos activos',x,y,18,C.ink,true)
            local list={}; for _,p in pairs(pm.processes) do list[#list+1]=p end
            table.sort(list,function(a,b) return a.pid<b.pid end)
            local rowH=math.max(20,math.min(26,math.floor((w.h-TITLE-40)/pm.limit)))
            for i,p in ipairs(list) do
                local yy=y+30+(i-1)*rowH; rect(x,yy,w.w-24,rowH-2,C.card)
                text(short('#'..p.pid..' '..p.title,29),x+4,yy+3,11,C.ink)
                text(p.done and 'Finalizado' or (p.hidden and 'Minimizado' or 'En espera'),x+w.w-210,yy+3,10,C.muted)
                button('Cerrar',x+w.w-102,yy,75,rowH-2,C.red)
                w.hits[#w.hits+1]={x=x+w.w-102,y=yy,w=75,h=rowH-2,fn=function() close(p) end}
            end
            if #list==0 then text('No hay aplicaciones abiertas',x,y+35,12,C.muted) end
        end
        local function drawWindow(w)
            round(w.x+3,w.y+4,w.w,w.h,9,C.shadow)
            round(w.x,w.y,w.w,w.h,9,C.panel)
            round(w.x,w.y,w.w,TITLE,7,C.frame)
            if active==w then rect(w.x+8,w.y+TITLE-2,w.w-16,2,C.accent) end
            text(short(w.title,math.floor((w.w-92)/7)),w.x+10,w.y+6,13,C.ink,true)
            button('-',w.x+w.w-72,w.y+3,20,20,C.card)
            if w.kind~='launcher' then
                local px,py=w.x+w.w-48,w.y+3
                round(px,py,20,20,4,C.card)
                local function outline(a,b)
                    rect(a,b,9,1,C.ink); rect(a,b+8,9,1,C.ink); rect(a,b,1,9,C.ink); rect(a+8,b,1,9,C.ink)
                end
                if w.restore then outline(px+8,py+4); rect(px+4,py+8,9,9,C.card); outline(px+4,py+8) else outline(px+6,py+6) end
            end
            button('X',w.x+w.w-25,w.y+3,20,20,C.red)
            if w.kind=='app' then renderApp(w)
            elseif w.kind=='settings' then drawSettings(w)
            elseif w.kind=='files' or w.kind=='guard' or w.kind=='bank' then drawNative(w)
            elseif w.kind=='tasks' then pm.drawTasks(w)
            elseif w.kind=='launcher' then
                desktop.startHits={}
                text('Todas las aplicaciones',w.x+14,w.y+TITLE+8,13,C.ink,true)
                local per=pageSize(w); local pages=math.max(1,math.ceil(#catalog/per)); w.page=clamp(w.page,1,pages)
                local tile=math.floor((w.w-20)/4)
                for i=1,per do
                    local item=catalog[(w.page-1)*per+i]
                    if item then
                        local x=w.x+10+((i-1)%4)*tile; local y=w.y+TITLE+30+math.floor((i-1)/4)*52
                        round(x+2,y,tile-4,48,5,C.card)
                        icon(x+math.floor(tile/2)-12,y+3,item.meta,item.title,25)
                        text(short(item.title,15),x+5,y+31,10,C.ink)
                        desktop.startHits[#desktop.startHits+1]={x=x,y=y,w=tile,h=48,item=item}
                    end
                end
                local y=w.y+w.h-29
                button('<',w.x+10,y,30,22); button('>',w.x+45,y,30,22)
                text(w.page..' / '..pages,w.x+83,y+5,11,C.muted)
                button('Apagar',w.x+w.w-164,y,70,22,C.card)
                button('Reiniciar',w.x+w.w-88,y,78,22,C.card)
            else
                logo(w.x+12,w.y+40,30)
                text('WorldOS '..version,w.x+52,w.y+42,20,C.ink,true)
                text('Desktop Edition',w.x+52,w.y+65,12,C.muted)
                text('DirectGPU  |  '..W..' x '..H,w.x+12,w.y+90,12,C.muted)
                text('ID '..os.getComputerID()..'   Saldo $'..tostring(balance()),w.x+12,w.y+108,12,C.green)
                text('F9: salir a CraftOS',w.x+12,w.y+126,11,C.muted)
            end
        end
        local function drawDesktop()
            -- Soft layered wallpaper, no external assets.
            for j=0,15 do
                local f=j/15
                rect(0,math.floor(j*(H-TASK)/16),W,math.ceil((H-TASK)/16),{math.floor(218-70*f),math.floor(235-48*f),math.floor(251-15*f)})
            end
            for j=0,7 do
                local f=j/7
                round(math.floor(W*(0.42+f*0.045)),math.floor(H*(0.13+f*0.045)),math.floor(W*(0.55-f*0.04)),math.floor(H*(0.72-f*0.04)),math.floor(H*0.21),{math.floor(115+f*11),math.floor(170+f*8),math.floor(239+f*2)})
            end
            local bg=svc.getDesktop().bg
            if bg and bg~='lightGray' and colors[bg] then
                local r,g,b=parent.getPaletteColor(colors[bg]); rect(0,0,W,H-TASK,{math.floor(r*190+45),math.floor(g*190+45),math.floor(b*190+45)})
            end
            text('WorldOS 2',14,10,16,C.ink,true)
            text('Escritorio',14,31,11,C.muted)
            desktop.hits={}
            local tileW,tileH=90,62
            local nrows=math.max(1,math.floor((H-TASK-78)/tileH))
            local ncols=math.max(1,math.floor((W-20)/tileW))
            local per=nrows*ncols
            local pages=math.max(1,math.ceil(#desktop.items/per)); desktop.page=clamp(desktop.page,1,pages)
            for i=1,per do
                local item=desktop.items[(desktop.page-1)*per+i]
                if item then
                    local x=10+math.floor((i-1)/nrows)*tileW; local y=51+((i-1)%nrows)*tileH
                    icon(x+27,y+2,item.meta,item.title,34)
                    text(short(item.title,14),x+4,y+39,10,C.ink,true)
                    desktop.hits[#desktop.hits+1]={x=x,y=y,w=tileW,h=tileH,item=item}
                end
            end
            if #desktop.items==0 then text('Las apps de la Tienda apareceran aqui.',14,65,12,C.muted) end
            if pages>1 then
                button('<',12,H-TASK-25,28,20); button('>',44,H-TASK-25,28,20)
                text(desktop.page..' / '..pages,80,H-TASK-21,11,C.ink)
                desktop.pages=pages
            else desktop.pages=1 end
        end
        function pm.overlay()
            if pm.notice then
                local n=pm.notice; round(W-270,8,260,50,6,C.panel)
                text(short(n.title,31),W-260,15,12,C.ink,true); text(short(n.message,38),W-260,34,10,C.muted)
            end
            if not pm.payment then return end
            local p=pm.payment; local x,y=math.floor((W-390)/2),math.floor((H-194)/2)
            rect(0,0,W,H,{37,52,75}); round(x,y,390,194,8,C.panel)
            text('WorldPay | Autorizacion del sistema',x+14,y+12,15,C.ink,true)
            text('App: '..short(p.owner.originalTitle,37),x+14,y+41,12,C.ink)
            text('Destino: equipo #'..p.destination,x+14,y+62,12,C.ink)
            text(short(p.description,48),x+14,y+82,11,C.muted)
            text(('Importe: $%.2f'):format(p.amount),x+14,y+106,19,C.ink,true)
            button('Cancelar',x+14,y+150,140,29,C.card); button('Autorizar',x+235,y+150,140,29,C.accent)
            p.cancel={x+14,y+150,140,29}; p.accept={x+235,y+150,140,29}
        end
        local function draw()
            if full and not full.hidden then
                gpu.clear(id,0,0,0); if full.kind=='app' then renderApp(full) else drawNative(full) end; pm.overlay(); gpu.updateDisplay(id); dirty=false; return
            end
            gpu.clear(id,C.bg[1],C.bg[2],C.bg[3]); drawDesktop()
            for _,w in ipairs(windows) do if not w.hidden then drawWindow(w) end end
            rect(0,H-TASK,W,TASK,C.bar); rect(0,H-TASK,W,1,C.frame)
            desktop.taskHits={}
            local pins={{kind='start',title='Inicio'},{kind='pin',title='Archivos'},{kind='pin',title='Tienda'},{kind='pin',title='Configuracion'},{kind='about',title='Sistema'}}
            if nativeWindows.Antivirus then pins[#pins+1]={kind='native',title='Antivirus'} end
            if nativeWindows['WorldPay Banking'] then pins[#pins+1]={kind='native',title='WorldPay Banking'} end
            local processes={}; for _,p in pairs(pm.processes) do processes[#processes+1]=p end
            table.sort(processes,function(a,b) return a.pid<b.pid end)
            for _,p in ipairs(processes) do pins[#pins+1]={kind='app',title=p.title,process=p} end
            local step=math.min(40,math.floor((W-120)/#pins)); local base=math.floor((W-#pins*step)/2); local y=H-TASK+3
            for i,p in ipairs(pins) do
                local x=base+(i-1)*step
                local selected=(p.title=='Configuracion' and active==settings) or (p.kind=='start' and not launcher.hidden) or (p.kind=='app' and active==p.process) or (p.kind=='about' and active==about) or (nativeWindows[p.title] and active==nativeWindows[p.title])
                round(x,y,step-3,28,5,selected and C.card or C.bar)
                if p.kind=='start' then logo(x+9,y+5,19)
                else icon(x+7,y+3,'',p.title,23) end
                if selected then rect(x+12,y+26,12,2,C.accent) end
                desktop.taskHits[#desktop.taskHits+1]={x=x,y=y,w=step-3,h=28,kind=p.kind,title=p.title,process=p.process}
            end
            text(textutils.formatTime(os.time('local'),true),W-49,H-23,11,C.ink,true)
            if debug then text(short('GPU '..eventCount..' '..lastEvent,25),7,H-23,10,C.ink)
            elseif status~='Listo' then text(short(status,21),7,H-23,10,C.muted) end
            pm.overlay(); gpu.updateDisplay(id); dirty=false
        end
        local function hitWindow(x,y)
            if full then return full end
            for i=#windows,1,-1 do local w=windows[i]; if not w.hidden and inside(x,y,w.x,w.y,w.w,w.h) then return w end end
        end
        local function cell(w,x,y)
            if w.canvas then local bx,by,sc=pm.canvasGeometry(w); if inside(x,y,bx,by,320*sc,180*sc) then return math.floor((x-bx)/sc),math.floor((y-by)/sc) end; return end
            local bx,by,cw,ch=geometry(w)
            local a,b=math.floor((x-bx)/cw)+1,math.floor((y-by)/ch)+1
            if a>=1 and a<=cols and b>=1 and b<=rows then return a,b end
        end
        local function move(x,y)
            if not drag then return end
            drag.w.x=x-drag.dx; drag.w.y=y-drag.dy; constrain(drag.w); dirty=true
        end
        local function startDrag(w,x,y)
            if w.restore or full==w then return end
            w.anim=nil
            drag={w=w,dx=x-w.x,dy=y-w.y,moved=false,latched=false}; focus(w)
        end
        local function click(x,y,b)
            if full then
                local w=full; if w.kind~='app' then if b==1 then nativeHit(w,x,y) end; return end
                local a,c=cell(w,x,y)
                if a then resumeApp(w,'mouse_click',b,a,c); if not w.closed then resumeApp(w,'mouse_up',b,a,c) end end
                return
            end
            if y>=H-TASK then
                if b~=1 then return end
                for _,p in ipairs(desktop.taskHits) do
                    if inside(x,y,p.x,p.y,p.w,p.h) then
                        if p.kind=='start' then catalog=allItems(); toggle(launcher)
                        elseif p.kind=='about' then toggle(about)
                        elseif p.kind=='app' and p.process then app=p.process; toggle(p.process)
                        elseif nativeWindows[p.title] then toggle(nativeWindows[p.title])
                        elseif p.title=='Configuracion' then toggle(settings)
                        else for _,item in ipairs(items) do if item.title==p.title then openApp(item); break end end end
                        return
                    end
                end
                return
            end
            local w=hitWindow(x,y)
            if not w then
                if b==1 then
                    if not launcher.hidden then launcher.hidden=true; refocus() end
                    if desktop.pages>1 and y>=H-TASK-25 and x<72 then
                        desktop.page=clamp(desktop.page+(x<42 and -1 or 1),1,desktop.pages)
                    else
                        for _,hit in ipairs(desktop.hits) do
                            if inside(x,y,hit.x,hit.y,hit.w,hit.h) then openApp(hit.item); return end
                        end
                    end
                end
                active=nil; dirty=true; return
            end
            focus(w)
            if y<w.y+TITLE then
                if b~=1 then return end
                if x>=w.x+w.w-25 then close(w)
                elseif x>=w.x+w.w-48 and w.kind~='launcher' then maximize(w)
                elseif x>=w.x+w.w-72 then minimize(w)
                else startDrag(w,x,y); if drag then drag.latched=true; status='Mover: pulsa otra vez para colocar' end end
            elseif (w.kind=='files' or w.kind=='guard' or w.kind=='tasks' or w.kind=='bank') and b==1 then nativeHit(w,x,y)
            elseif w==settings and b==1 then
                for _,h in ipairs(configHits) do if inside(x,y,h.x,h.y,h.w,h.h) then h.fn(); break end end
            elseif w.kind=='launcher' and b==1 then
                local per=pageSize(w)
                if y>=w.y+w.h-29 then
                    if x<w.x+42 then w.page=math.max(1,w.page-1)
                    elseif x<w.x+80 then w.page=math.min(math.max(1,math.ceil(#catalog/per)),w.page+1)
                    elseif x>=w.x+w.w-164 then
                        local target=x>=w.x+w.w-88 and 'Reiniciar' or 'Apagar'
                        -- Invoke the existing system actions, including their logging.
                        for _,item in ipairs(items) do if item.title==target then openApp(item); break end end
                    end
                else
                    for _,hit in ipairs(desktop.startHits) do if inside(x,y,hit.x,hit.y,hit.w,hit.h) then openApp(hit.item); break end end
                end
            elseif w.kind=='app' then
                local a,c=cell(w,x,y); if a then resumeApp(w,'mouse_click',b,a,c); if not w.closed then resumeApp(w,'mouse_up',b,a,c) end end
            end
            dirty=true
        end
        local function mouse(e)
            if type(e)~='table' or type(e.x)~='number' or type(e.y)~='number' then return end
            local t,x,y,b=e.type,e.x,e.y,e.button or 1
            if pm.payment then
                local p=pm.payment
                if t=='mouse_up' and p.ignoreRelease then p.ignoreRelease=false
                elseif t=='mouse_up' and b==1 and p.accept then
                    if inside(x,y,table.unpack(p.accept)) then pm.finishPayment(true) elseif inside(x,y,table.unpack(p.cancel)) then pm.finishPayment(false) end
                end
                press=nil; drag=nil; appMouse=nil; return
            end
            if t=='drag' then t='mouse_drag' end
            eventCount=eventCount+1; lastEvent=tostring(t)..' '..x..','..y
            if debug then dirty=true end
            if t=='mouse_click' or t=='mouse_down' then
                if drag and drag.latched then press={place=true}; return end
                if press and press.x==x and press.y==y then return end
                press={x=x,y=y,b=b}
                local w=hitWindow(x,y)
                if b==1 and not full and y<H-TASK and w and y<w.y+TITLE and x<w.x+w.w-72 then startDrag(w,x,y)
                elseif w and w.kind=='app' and (full or y>=w.y+TITLE) then
                    focus(w); local a,c=cell(w,x,y)
                    if a then appMouse={w=w,b=b}; pm.down=true; resumeApp(w,'mouse_click',b,a,c); pm.down=false end
                end
            elseif t=='mouse_drag' then
                if drag then drag.latched=false; drag.moved=true; move(x,y)
                elseif appMouse then local w=appMouse.w; local a,c=cell(w,x,y); if a then resumeApp(w,'mouse_drag',appMouse.b,a,c) end
                elseif b==1 then
                    local w=hitWindow(x,y)
                    if not full and w and y<w.y+TITLE and x<w.x+w.w-72 then startDrag(w,x,y); if drag then drag.moved=true end end
                end
            elseif t=='mouse_move' and drag and drag.latched then move(x,y)
            elseif t=='mouse_up' then
                if drag then
                    if drag.latched or drag.moved or (press and press.x and (math.abs(x-press.x)+math.abs(y-press.y)>3)) then move(x,y); drag=nil; status='Ventana colocada'
                    else drag=nil; status='Listo' end
                elseif appMouse then
                    local w=appMouse.w; local a,c=cell(w,x,y); if a then resumeApp(w,'mouse_up',appMouse.b,a,c) end
                else click(x,y,b) end
                press=nil; appMouse=nil; dirty=true
            elseif t=='mouse_scroll' and hitWindow(x,y) and (hitWindow(x,y).kind=='files' or hitWindow(x,y).kind=='guard') then
                local w=hitWindow(x,y); local d=e.direction or e.scroll or e.delta
                if type(d)=='number' and not (form and form.owner==w) then
                    if w.preview then w.preview.offset=math.max(0,math.min(math.max(0,#w.preview.lines-(w.per or 1)+1),w.preview.offset+d))
                    else w.offset=math.max(0,w.offset+d) end; dirty=true
                end
            elseif t=='mouse_scroll' and hitWindow(x,y) and hitWindow(x,y).kind=='app' then
                local w=hitWindow(x,y); local a,c=cell(w,x,y); local d=e.direction or e.scroll or e.delta
                if a and type(d)=='number' then resumeApp(w,'mouse_scroll',d,a,c) end
            end
        end
        windows[#windows+1]=launcher; windows[#windows+1]=about; windows[#windows+1]=settings
        constrain(launcher); constrain(about)
        draw(); local tick=os.startTimer(0.05); local clock=textutils.formatTime(os.time('local'),true)
        local refreshTicks=0
        while running do
            local e={os.pullEventRaw()}; local t=e[1]
            if t=='terminate' or (t=='key' and e[2]==keys.f9) then running=false
            elseif pm.payment and (t=='key' or t=='key_up' or t=='char' or t=='paste') then
                if t=='key' and e[2]==keys.escape then pm.finishPayment(false) end
            elseif t=='worldos_launch_app' and type(e[2])=='string' then if not pm.payment then openApp({title=tostring(e[3] or fs.getName(e[2])),meta='App',path=e[2]}) end
            elseif t=='worldos_open_settings' then if not pm.payment then focus(settings) end
            elseif t=='worldos_open_bank' then if not pm.payment then nativeOpen('WorldPay Banking') end
            elseif t=='rednet_message' and e[4]=='WORLDOS_WORLDPAY' then pm.bank.response(e); pm.dispatch(e)
            elseif active and active.kind=='bank' and active.confirm and t=='key' and e[2]==keys.escape then active.confirm=nil; dirty=true
            elseif t=='key' and e[2]==keys.f11 then fullScreen(active)
            elseif t=='key' and e[2]==keys.f10 then
                if drag then drag=nil; status='Movimiento cancelado'; dirty=true elseif active then close(active) end
            elseif t=='key' and e[2]==keys.f7 then nativeOpen('Procesos')
            elseif t=='key' and e[2]==keys.f8 then debug=not debug; dirty=true
            elseif t=='key' and e[2]==keys.escape and full and not form then full=nil; dirty=true
            elseif form and (active==settings or form.owner==active) and (t=='char' or t=='paste' or t=='key') then
                if t=='char' or t=='paste' then form.value=(form.value..e[2]):sub(1,128)
                elseif e[2]==keys.backspace then form.value=form.value:sub(1,-2)
                elseif e[2]==keys.escape then form=nil
                elseif e[2]==keys.enter then local f=form; form=nil; f.callback(f.value) end; dirty=true
            elseif t=='key' and e[2]==keys.escape and drag then drag=nil; dirty=true
            elseif t=='key' and e[2]==keys.escape and not launcher.hidden then close(launcher)
            elseif t=='timer' and e[2]==tick then
                for i=1,64 do local v=gpu.pollEvent(id); if not v then break end; mouse(v) end
                for _,w in ipairs(windows) do
                    if w.anim and not w.hidden then
                        local delta=w.y-w.anim.target; w.y=w.anim.target+math.floor(delta*0.48)
                        if w.y==w.anim.target then w.anim=nil end; dirty=true
                    end
                end
                if nativeWindows.Antivirus then scanStep(nativeWindows.Antivirus) end
                if nativeWindows['WorldPay Banking'] then pm.bank.tick(nativeWindows['WorldPay Banking']) end
                if pm.notice and os.clock()>=pm.notice.untilTime then pm.notice=nil; dirty=true end
                local now=textutils.formatTime(os.time('local'),true); if now~=clock then clock=now; dirty=true end
                refreshTicks=refreshTicks+1; if refreshTicks>=20 then refreshTicks=0; refreshDesktop() end
                tick=os.startTimer(0.05)
                if dirty and running then draw() end
            elseif t=='key' or t=='key_up' or t=='char' or t=='paste' then
                if active and active.kind=='app' then resumeApp(active,table.unpack(e)) end
            elseif t~='mouse_click' and t~='mouse_up' and t~='mouse_drag' and t~='mouse_scroll' then
                pm.dispatch(e)
            end
        end
        for _,p in pairs(pm.processes) do for t in pairs(p.timers) do pcall(os.cancelTimer,t) end end
        if os.cancelTimer then os.cancelTimer(tick) end
    end
    local ok,err=pcall(main)
    term.redirect(parent)
    if type(id)=='number' and id>=0 then pcall(gpu.removeDisplay,id) end
    if not ok then printError('WorldOS 2 GPU: '..tostring(err)); sleep(1) end
    return ok
end
]==], "@worldos_gpu_engine", "t", _ENV))()

worldos2_startup_ui = assert(load([==[
return function(mode, getPassword, setPassword, configured, log, sound)
    local gpu=peripheral.find('directgpu')
    if not gpu then return false end
    local id,tick
    local function run()
        id=gpu.createDisplay('gui',640,360)
        if type(id)~='number' or id<0 then return false end
        local info=gpu.getDisplayInfo(id) or {}
        local W,H=tonumber(info.pixelWidth) or 640,tonumber(info.pixelHeight) or 360
        if W<400 or H<260 then return false end
        local mx,my=math.floor(W/2),math.floor(H/2)
        local function rect(x,y,w,h,r,g,b) gpu.fillRect(id,math.floor(x),math.floor(y),math.floor(w),math.floor(h),r,g,b) end
        local function box(x,y,w,h,r,g,b)
            if gpu.drawRoundedRect then gpu.drawRoundedRect(id,math.floor(x),math.floor(y),math.floor(w),math.floor(h),8,r,g,b,true) else rect(x,y,w,h,r,g,b) end
        end
        local function text(s,x,y,size,r,g,b,bold)
            gpu.drawText(id,s,math.floor(x),math.floor(y),r,g,b,'Arial',size,bold and 'bold' or 'plain')
        end
        local function logo(x,y,n)
            local r=math.floor(n/2); local cx,cy=x+r,y+r
            for dy=-r+1,r-1 do
                local span=math.floor(math.sqrt(r*r-dy*dy)); local mer=math.floor(span*0.46)
                rect(cx-span,cy+dy,span*2+1,1,75,152,250)
                rect(cx-mer,cy+dy,1,1,245,250,255); rect(cx+mer,cy+dy,1,1,245,250,255)
                if dy==0 or dy==math.floor(r/2) or dy==-math.floor(r/2) then rect(cx-span+1,cy+dy,math.max(1,span*2-1),1,245,250,255) end
            end
        end
        if mode=='boot' or mode=='login' then
            for i=1,36 do
                gpu.clear(id,13,22,39)
                logo(mx-25,my-67,50)
                text('WorldOS 2',mx-61,my-3,23,244,248,255,true)
                text('Iniciando el sistema',mx-67,my+30,13,159,181,211)
                for j=0,7 do local fade=(i-j)%8; local v=math.max(0,1-fade/6); rect(mx-32+j*9,my+61,5,5,math.floor(46+52*v),math.floor(67+100*v),math.floor(97+158*v)) end
                gpu.updateDisplay(id); sleep(0.085)
            end
            if mode=='boot' then return true end
        end
        if gpu.enableMouseEvents then pcall(gpu.enableMouseEvents,id,true) end
        if gpu.clearEvents then pcall(gpu.clearEvents,id) end
        local saved=getPassword(); local state=saved and 'login' or configured and 'welcome' or 'setup'
        local value,first,message='',nil,''; local attempts=0; local complete=false
        local function draw()
            gpu.clear(id,207,226,250)
            for i=0,9 do rect(0,math.floor(i*H/10),W,math.ceil(H/10),215-i*5,233-i*4,251-i) end
            box(mx-154,my-120,308,240,248,250,255)
            logo(mx-16,my-101,32)
            text('WorldOS 2',mx-58,my-59,22,25,42,68,true)
            local title=state=='login' and 'Inicia sesion' or (state=='setup' or state=='welcome') and 'Bienvenido a tu equipo' or state=='new' and 'Crea una contrasena' or 'Confirma la contrasena'
            text(title,mx-127,my-24,14,42,62,89,true)
            if state=='welcome' then
                text('Tu escritorio esta listo.',mx-127,my+2,12,65,87,115)
                box(mx-127,my+46,254,31,22,103,214); text('Entrar',mx-116,my+54,13,255,255,255,true)
            elseif state=='setup' then
                text('Elige como quieres entrar a WorldOS.',mx-127,my+2,12,65,87,115)
                box(mx-127,my+30,254,28,22,103,214); text('Crear contrasena',mx-116,my+37,13,255,255,255,true)
                box(mx-127,my+65,254,28,224,233,245); text('Continuar sin contrasena',mx-116,my+72,12,26,43,69,true)
            else
                box(mx-127,my+2,254,34,225,234,247)
                text(#value==0 and 'Contrasena' or string.rep('*',math.min(32,#value)),mx-118,my+11,13,42,62,89)
                box(mx-127,my+46,254,31,22,103,214); text('Continuar',mx-116,my+54,13,255,255,255,true)
                text(message,mx-127,my+85,11,177,52,66)
            end
            gpu.updateDisplay(id)
        end
        local function submit()
            if state=='welcome' then complete=true
            elseif state=='setup' then state='new'; value=''; message=''
            elseif state=='new' then
                if #value==0 then message='Escribe una contrasena' else first=value; value=''; state='confirm'; message='' end
            elseif state=='confirm' then
                if value==first then setPassword(value); log('Sistema configurado con contraseña','SECURITY'); complete=true
                else state='new'; first=nil; value=''; message='Las contrasenas no coinciden' end
            elseif value==saved then log('Login exitoso','SECURITY'); complete=true
            else
                attempts=attempts+1; value=''; message='Contrasena incorrecta'; log('Intento de login fallido #'..attempts,'SECURITY')
                if attempts>=3 then message='Bloqueado durante 5 segundos'; draw(); sleep(5); attempts=0; message='Intentalo de nuevo'; if gpu.clearEvents then pcall(gpu.clearEvents,id) end end
            end
        end
        draw(); tick=os.startTimer(0.1)
        while not complete do
            local ev,a=os.pullEventRaw()
            if ev=='terminate' then return false
            elseif ev=='char' and state~='setup' and state~='welcome' and #value<128 then value=value..a; draw()
            elseif ev=='paste' and state~='setup' and state~='welcome' then value=(value..a):sub(1,128); draw()
            elseif ev=='key' and a==keys.backspace then value=value:sub(1,-2); draw()
            elseif ev=='key' and a==keys.enter then submit(); if not complete then draw() end
            elseif ev=='timer' and a==tick then
                for i=1,48 do
                    local e=gpu.pollEvent(id); if not e then break end
                    if e.type=='mouse_up' and e.button==1 and type(e.x)=='number' and type(e.y)=='number' and e.x>=mx-127 and e.x<mx+127 then
                        if state=='setup' and e.y>=my+65 and e.y<my+93 then setPassword(''); log('Sistema configurado sin contraseña','SECURITY'); complete=true
                        elseif (state=='setup' and e.y>=my+30 and e.y<my+58) or (state~='setup' and e.y>=my+46 and e.y<my+77) then submit() end
                        if not complete then draw() else break end
                    end
                end
                if not complete then tick=os.startTimer(0.1) end
            end
        end
        if sound then pcall(sound,'unlock') end
        return true
    end
    local ok,result=pcall(run)
    if tick and os.cancelTimer then pcall(os.cancelTimer,tick) end
    if type(id)=='number' and id>=0 then pcall(gpu.removeDisplay,id) end
    return ok and result==true
end

]==], "@worldos2_startup", "t", _ENV))()

-- Keep the startup and desktop in separate closures for Cobalt's upvalue limit.
local system_kernel = {}
function system_kernel.boot()
    -- Cargar tema guardado
    load_theme()
    load_notifications_cfg()
    load_capability()
    apply_server_policy(load_server_policy())
    
    -- La animacion GPU se dibuja junto al login, en el mismo display.
    write_log("Sistema iniciado", "SYSTEM")
    
    -- Seleccion de perfil de capacidades (solo primera vez)
    ensure_capability_selected()
    capability.session_start = now_ms()
    auto_import_hardware_from_disk()
    ensure_ai_server()
    if not sync_server_policy() then
        ensure_ai_server()
        sync_server_policy()
    end

    -- Pantalla de login (omitida si se está hosteando)
    local hosting_state = load_hosting_state()
    if hosting_state.web then
        HOST_STATE.web_enabled = true
    end
    if hosting_state.appstore then
        HOST_STATE.appstore_enabled = true
        HOST_STATE.appstore_cfg = load_appstore_cfg()
    end
    if getPassword() or (not HOST_STATE.web_enabled and not HOST_STATE.appstore_enabled) then
        if not worldos2_startup_ui("login", getPassword, setPassword, fs.exists(PASS_PATH), write_log, play_sound) then
            anim_boot()
            login_screen()
        end
    else
        anim_boot()
    end

    if HOST_STATE.web_enabled then
        web_host_panel()
    end
    if HOST_STATE.appstore_enabled then
        appstore_host_panel()
    end

    appstore_check_updates()
end

function system_kernel.desktop()
        local menu_items = {
            {num = "1", title = "Impresora", meta = "Documento", action = app_impresora},
            {num = "2", title = "Configuracion", meta = "Tema y sistema", action = app_config},
            {num = "3", title = "Tienda", meta = "Cloud", action = app_appstore_client},
            {num = "4", title = "Mis Apps", meta = "Lanzador", action = app_instaladas},
            {num = "5", title = "DevStudio", meta = "Crear Apps", action = app_devstudio},
            {num = "6", title = "Borrar Apps", meta = "Gestion", action = app_admin_apps},
            {num = "7", title = "Archivos", meta = "Explorador", action = app_filemanager},
            {num = "8", title = "Ejecutar Disco", meta = "Portables", action = app_abrir_disquete},
            {num = "9", title = "WorldAI", meta = "Asistente", action = app_worldai},
            {num = "10", title = "Chat P2P", meta = "Mensajeria", action = app_chat},
            {num = "11", title = "Antivirus", meta = "WorldGuard", action = app_antivirus},
            {num = "12", title = "Apagar", meta = "Sistema", action = function()
                cls(colors.black, colors.white)
                draw_centered_text(10, "Cerrando WorldOS...", colors.black, colors.white)
                play_sound("success")
                write_log("Sistema apagado", "SYSTEM")
                sleep(1.5)
                os.shutdown()
            end},
            {num = "13", title = "Reiniciar", meta = "Sistema", action = function()
                cls(colors.black, colors.white)
                draw_centered_text(10, "Reiniciando sistema...", colors.black, colors.white)
                play_sound("success")
                write_log("Sistema reiniciado", "SYSTEM")
                sleep(1.5)
                os.reboot()
            end},
            {num = "14", title = "WorldPay Banking", meta = "Finanzas", action = app_banco},
            {num = "15", title = "WorldWeb", meta = "Internet", feature = "worldweb_menu", action = function()
                local allowed, reason = is_feature_allowed("worldweb_menu")
                if not allowed then
                    feature_blocked_screen("WORLDWEB", reason)
                    return
                end
                cls()
                header("WORLDWEB MENU")
                print("")
                print("  Internet Services                    ")
                print("")
                print("1.  Navegador Web (WorldWeb)")
                print("2.  Crear/Hostear mi Sitio Web")
                print("3.  Volver")

                io.write("\n Opcion: ")
                local web_op = read()
                play_sound("click")

                if web_op == "1" then
                    app_web_browser()
                elseif web_op == "2" then
                    app_web_server()
                end
            end},
            {num = "16", title = "Tienda local", meta = "Disco", action = app_tienda_disquete}
        }

        menu_items[#menu_items+1] = {title="WorldCards",meta="Finanzas",action=app_crear_tarjetas}
        worldgpu_desktop(menu_items, build_desktop_items, is_feature_allowed,
            feature_blocked_screen, control_center, getSaldo, WORLDOS_VERSION, app_worldas, system_kernel.services())
        term.setBackgroundColor(colors.black); term.setTextColor(colors.white); term.clear(); term.setCursorPos(1,1)
        print("WorldOS 2 | CraftOS (ejecuta el archivo para volver)")
end

function system_kernel.services()
            return {
                getPassword=getPassword, setPassword=setPassword, setTheme=SET_THEME, explorerFS=explorerFS,
                getDesktop=load_desktop_config, saveDesktop=save_desktop_config,
                log=write_log, update=perform_system_update,
                bank={getPin=get_bank_pin,setPin=set_bank_pin,normalize=normalize_pin,
                    history=function()
                        local list={}; local path='/world_data/logs/system.log'
                        if fs.exists(path) then local f=fs.open(path,'r'); if f then
                            while true do local line=f.readLine(); if not line then break end; if line:find('[TRANSACTION]',1,true) then list[#list+1]=line; if #list>100 then table.remove(list,1) end end end; f.close()
                        end end
                        local result={}; for i=#list,1,-1 do result[#result+1]=list[i] end; return result
                    end,
                    redeem=function()
                        local drive=peripheral.find('drive')
                        if not drive or not drive.isDiskPresent() or not drive.getMountPath() then return false,'Inserta una WorldCard en la disquetera' end
                        local path=fs.combine(drive.getMountPath(),'worldcard.data')
                        if not fs.exists(path) or fs.isDir(path) then return false,'WorldCard no valida o ya usada' end
                        local f=fs.open(path,'r'); if not f then return false,'No se pudo leer la tarjeta' end
                        local value=tonumber(f.readAll()); f.close()
                        if not value or value~=value or value<=0 or value==math.huge then return false,'Valor de tarjeta no valido' end
                        if fs.isReadOnly(path) then return false,'Tarjeta de solo lectura' end
                        local old=getSaldo(); setSaldo(old+value)
                        local ok=pcall(fs.delete,path); if not ok or fs.exists(path) then setSaldo(old); return false,'No se pudo consumir la tarjeta; saldo restaurado' end
                        pcall(drive.setDiskLabel,'WorldCard Usada'); pcall(write_log,'Tarjeta canjeada: $'..value,'TRANSACTION')
                        return true,'WorldCard canjeada: +$'..value
                    end},
                pay=function(amount,dest,app,description)
                    if type(amount)~='number' or amount~=amount or amount<0.01 or amount>100000000 or type(dest)~='number' or dest<0 or dest%1~=0 or dest>2147483647 or dest==os.getComputerID() then return false,'Datos invalidos' end
                    if not rednet.isOpen() then return false,'Modem no disponible' end
                    if not subSaldo(amount) then return false,'Saldo insuficiente' end
                    local ok,sent=pcall(rednet.send,dest,{monto=amount},'WORLDOS_BIZUM')
                    if not ok or not sent then addSaldo(amount); return false,'Envio fallido; saldo devuelto' end
                    pcall(write_log,'API WorldPay: '..app..' -> ID '..dest..' $'..amount..' | '..description,'TRANSACTION')
                    return true,'Enviado; recepcion no verificada'
                end,
                theme=function() if fs.exists("/world_data/theme.cfg") then local f=fs.open("/world_data/theme.cfg","r"); local v=f.readAll(); f.close(); return v end; return "claro" end,
                notify=function(v) if v~=nil then notifications_enabled=v; save_notifications_cfg() end; return notifications_enabled end
            }
end

function system_kernel.run()
    system_kernel.boot()
    system_kernel.desktop()
end

-- ============================================================
-- 11. PUNTO DE ENTRADA - EJECUCIÓN PRINCIPAL
-- ============================================================
-- Iniciar sistema con multitarea:
-- - Thread 1: Kernel (Interfaz de usuario)
-- - Thread 2: Daemon de red (Recepción de Bizum en segundo plano)
-- ============================================================

print("\n")
print("  WorldOS " .. WORLDOS_VERSION .. " - Desktop Edition")
print("  Iniciando núcleo del sistema...      ")
print("\n")

write_log("WorldOS " .. WORLDOS_VERSION .. " iniciado", "BOOT")
sleep(0.5)

parallel.waitForAny(system_kernel.run, network_daemon, worldweb_host_daemon, appstore_host_daemon, update_daemon, worldguard_daemon)
