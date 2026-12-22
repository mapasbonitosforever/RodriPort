-- RodriPort: turns raw measures into display text, colors and bar widths.

local V = {}          -- values pushed to the skin as variables
local fanPeak = {}    -- highest RPM seen per fan sensor (hides unplugged fan headers)
local sensorsOnline = false
local ticks = 0

local function var(name) return tonumber(SKIN:GetVariable(name)) end
local function set(name, value) SKIN:Bang('!SetVariable', name, tostring(value)) end

local function clamp(x, a, b) if x < a then return a elseif x > b then return b end return x end

local function stateColor(v, warm, hot)
  if v == nil then return SKIN:GetVariable('TextLow') end
  if v >= hot then return SKIN:GetVariable('ColorHot') end
  if v >= warm then return SKIN:GetVariable('ColorWarm') end
  return SKIN:GetVariable('ColorOk')
end

-- Non-ASCII symbols come from the skin's variables so this file stays plain ASCII.
-- (Rainmeter hands Lua ANSI text, so only symbols in Windows-1252 survive the round trip.)
local DEG, DOT, DOWN, UP, ELL = '', '-', 'v', '^', '...'

local function commas(n)
  local s = tostring(math.floor(n + 0.5))
  local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
  return (out:gsub('^,', ''))
end

local function rate(bps)
  if bps >= 1048576 then return string.format('%.1fM', bps / 1048576) end
  if bps >= 1024 then return string.format('%.0fK', bps / 1024) end
  return string.format('%.0fB', bps)
end

-- ---------------------------------------------------------------- weather
local WMO = {
  [0]='Clear', [1]='Mostly clear', [2]='Partly cloudy', [3]='Overcast',
  [45]='Fog', [48]='Freezing fog',
  [51]='Light drizzle', [53]='Drizzle', [55]='Heavy drizzle',
  [56]='Freezing drizzle', [57]='Freezing drizzle',
  [61]='Light rain', [63]='Rain', [65]='Heavy rain',
  [66]='Freezing rain', [67]='Freezing rain',
  [71]='Light snow', [73]='Snow', [75]='Heavy snow', [77]='Snow grains',
  [80]='Light showers', [81]='Showers', [82]='Heavy showers',
  [85]='Snow showers', [86]='Snow showers',
  [95]='Thunderstorms', [96]='Storms, hail', [99]='Storms, hail',
}

local function num(s, key)
  local v = s and s:match('"' .. key .. '":%[?"?(%-?[%d%.]+)')
  return tonumber(v)
end

function ParseWeather()
  local raw = SKIN:GetMeasure('MeasureWeather'):GetStringValue()
  local cur = raw:match('"current":(%b{})')
  local day = raw:match('"daily":(%b{})')
  if not cur then return WeatherOffline() end

  local t     = num(cur, 'temperature_2m')
  local feels = num(cur, 'apparent_temperature')
  local hum   = num(cur, 'relative_humidity_2m')
  local code  = num(cur, 'weather_code')
  local hi    = num(day, 'temperature_2m_max')
  local lo    = num(day, 'temperature_2m_min')
  local rain  = num(day, 'precipitation_probability_max')
  local uv    = num(day, 'uv_index_max')
  local sunset = day and day:match('"sunset":%["[^"]*T(%d+:%d+)"')

  set('WxTemp', t and string.format('%.0f', t) .. DEG or '--' .. DEG)
  set('WxCond', WMO[code or -1] or 'Weather')
  local parts = {}
  if hi and lo then parts[#parts+1] = string.format('H %.0f%s  L %.0f%s', hi, DEG, lo, DEG) end
  if rain then parts[#parts+1] = string.format('Rain %d%%', rain) end
  set('WxLine', table.concat(parts, '  ' .. DOT .. '  '))
  local extra = {}
  if feels then extra[#extra+1] = string.format('Feels %.0f', feels) .. DEG end
  if hum then extra[#extra+1] = string.format('Humidity %d%%', hum) end
  if uv then extra[#extra+1] = string.format('UV %.0f', uv) end
  if sunset then extra[#extra+1] = 'Sunset ' .. sunset end
  set('WxExtra', table.concat(extra, '  ' .. DOT .. '  '))
  -- rain chance tints the condition line
  set('WxColor', (not rain or rain < 40) and SKIN:GetVariable('ColorCool') or stateColor(rain, 40, 70))
  SKIN:Bang('!UpdateMeterGroup', 'Wx')
end

function WeatherOffline()
  set('WxTemp', '--' .. DEG); set('WxCond', 'Weather unavailable'); set('WxLine', 'Retrying in 15 min')
  set('WxExtra', ''); set('WxColor', SKIN:GetVariable('TextLow'))
end

-- ---------------------------------------------------------------- fit to screen
-- Shrinks the widget when it is taller than the free space above the taskbar, and moves it
-- back inside that space when the taskbar (or a screen edge) covers part of it.
local GAP = 6                 -- free pixels kept above and below
local scale = 1
local lastX, lastY = nil, nil

local function screenVar(name) return tonumber((SKIN:ReplaceVariables('#' .. name .. '#'))) end

-- Rainmeter 5 lets the user zoom a skin; 4.5 has no such variable and leaves the text as is.
local function zoom() return tonumber((SKIN:ReplaceVariables('[$SkinZoomFactor]'))) or 1 end

-- Free area (screen minus taskbar) of the monitor that holds the middle of the widget.
local function workArea()
  local cx = SKIN:GetX() + SKIN:GetW() * zoom() / 2
  local cy = SKIN:GetY() + SKIN:GetH() * zoom() / 2
  for n = 1, 8 do
    local x, y = screenVar('SCREENAREAX@' .. n), screenVar('SCREENAREAY@' .. n)
    local w, h = screenVar('SCREENAREAWIDTH@' .. n), screenVar('SCREENAREAHEIGHT@' .. n)
    if x and y and w and h and cx >= x and cx < x + w and cy >= y and cy < y + h then
      return screenVar('WORKAREAX@' .. n), screenVar('WORKAREAY@' .. n),
             screenVar('WORKAREAWIDTH@' .. n), screenVar('WORKAREAHEIGHT@' .. n)
    end
  end
  return screenVar('WORKAREAX'), screenVar('WORKAREAY'), screenVar('WORKAREAWIDTH'), screenVar('WORKAREAHEIGHT')
end

local function fullHeight()
  return var('H') + var('ProcH') * var('ShowProcesses') - var('FanShift')
end

-- Picks the size. Returns true when it changed; the caller redraws.
function FitScale()
  local want = 1
  if var('FitToScreen') == 1 then
    local _, _, _, h = workArea()
    if h and h > 0 then
      want = clamp((h - 2 * GAP) / (fullHeight() * zoom()), var('MinScale') or 0.6, 1)
      want = math.floor(want * 100) / 100
    end
  end
  if want == scale then return false end
  scale = want
  set('Scale', scale)
  RebuildSun()
  return true
end

-- Runs every second. Waits until the widget has stayed put for a second, so it never fights a drag.
local function fitPosition()
  if var('FitToScreen') ~= 1 then return end
  local x, y = SKIN:GetX(), SKIN:GetY()
  local still = x == lastX and y == lastY
  lastX, lastY = x, y
  if not still then return end
  local ax, ay, aw, ah = workArea()
  if not (ax and ay and aw and ah) then return end
  local w, h = var('W') * scale * zoom(), fullHeight() * scale * zoom()
  local nx, ny = x, y
  if x + w > ax + aw then nx = ax + aw - w - GAP end
  if nx < ax then nx = ax end
  if y + h > ay + ah then ny = ay + ah - h - GAP end
  if ny < ay then ny = ay end
  nx, ny = math.floor(nx), math.floor(ny)
  if nx ~= x or ny ~= y then SKIN:Bang('!Move', tostring(nx), tostring(ny)) end
end

-- ---------------------------------------------------------------- sensors
local CPU_TEMP_PRIORITY = {
  ['Core (Tctl/Tdie)']=1, ['CPU Package']=2, ['Package']=3, ['Core (Tdie)']=4,
  ['Core (Tctl)']=5, ['Tdie']=6, ['Tctl']=7, ['Core Max']=8, ['Core Average']=9,
}

-- Show only as many fan rows as there are fans; with none, hide the section and move everything below it up.
local fanRowsShown = -1
local function setFanRows(n)
  if n == fanRowsShown then return end
  fanRowsShown = n
  for i = 1, 3 do
    SKIN:Bang(i <= n and '!ShowMeterGroup' or '!HideMeterGroup', 'FanRow' .. i)
  end
  SKIN:Bang(n > 0 and '!ShowMeterGroup' or '!HideMeterGroup', 'FanHead')
  set('FanShift', n == 0 and 100 or (3 - n) * 26)
  FitScale()
  SKIN:Bang('!UpdateMeter', '*'); SKIN:Bang('!Redraw')
end

function ParseSensors()
  local raw = SKIN:GetMeasure('MeasureLHM'):GetStringValue()
  local cpuT, cpuRank, cpuTMax = nil, 99, nil
  local gpuT, gpuLoad, cpuPower, cpuClock = nil, nil, nil, nil
  local gpuIntegrated = false
  local fans, controls = {}, {}

  local pos, found = 1, 0
  local P = '"Text":"([^"]*)","Min":"[^"]*","Value":"([^"]*)","Max":"[^"]*","SensorId":"([^"]*)","Type":"([^"]*)"'
  while true do
    local s, e, text, val, sid, typ = raw:find(P, pos)
    if not s then break end
    pos = e + 1
    found = found + 1
    local v = tonumber(raw:match('^,"RawMin":[^,]*,"RawValue":"?(%-?[%d%.eE%+]+)', pos))
    if not v then v = tonumber((val:gsub(',', '.')):match('%-?%d+%.?%d*')) end
    if v then
      local isCpu = sid:find('^/%a*cpu/') ~= nil
      local isGpu = sid:find('^/gpu') ~= nil
      local isIGpu = sid:find('^/gpu%-intel') ~= nil
      if typ == 'Temperature' and isCpu and not text:find('Distance') then
        local r = CPU_TEMP_PRIORITY[text]
        if r and r < cpuRank then cpuT, cpuRank = v, r end
        if not cpuTMax or v > cpuTMax then cpuTMax = v end
      elseif typ == 'Temperature' and isGpu and (text == 'GPU Core' or text == 'GPU Hot Spot' and not gpuT) then
        if not isIGpu or not gpuT then gpuT = v end
      elseif typ == 'Load' and isGpu and (text == 'GPU Core' or text == 'D3D 3D') then
        if not isIGpu or not gpuLoad then gpuLoad = v; gpuIntegrated = isIGpu end
      elseif typ == 'Power' and isCpu and (text == 'Package' or text == 'CPU Package') then
        cpuPower = v
      elseif typ == 'Clock' and isCpu and (text:find('Core #') or text:find('^Cores')) then
        if not cpuClock or v > cpuClock then cpuClock = v end
      elseif typ == 'Fan' then
        if v > (fanPeak[sid] or 0) then fanPeak[sid] = v end
        local name = text
        if isGpu and not name:find('GPU') then name = 'GPU ' .. name end
        fans[#fans+1] = { name = name, v = v, sid = sid }
      elseif typ == 'Control' and (text:find('Fan') or sid:find('/control/')) then
        local name = text
        if isGpu and not name:find('GPU') then name = 'GPU ' .. name end
        controls[#controls+1] = { name = name, v = v }
      end
    end
  end

  if found == 0 then return SensorsOffline() end
  sensorsOnline = true
  if not cpuT then cpuT = cpuTMax end

  local ok = SKIN:GetVariable('ColorOk')
  -- CPU temperature
  set('CpuTempText', cpuT and string.format('%.0f', cpuT) .. DEG or '--')
  set('CpuTempColor', stateColor(cpuT, var('CpuTempWarm'), var('CpuTempHot')))
  set('CpuTempBar', cpuT and clamp((cpuT - 25) / 80 * 100, 1, 100) or 1)
  local sub = {}
  if cpuPower then sub[#sub+1] = string.format('%.0f W', cpuPower) end
  if cpuClock then sub[#sub+1] = string.format('%.1f GHz', cpuClock / 1000) end
  set('CpuTempSub', #sub > 0 and table.concat(sub, '  ' .. DOT .. '  ') or 'Package')

  -- GPU: temperature when the GPU reports one; integrated graphics (e.g. Intel Iris Xe)
  -- usually only report load, so the tile switches to GPU load.
  if gpuT then
    set('GpuLabel', 'GPU temp')
    set('GpuTempText', string.format('%.0f', gpuT) .. DEG)
    set('GpuTempColor', stateColor(gpuT, var('GpuTempWarm'), var('GpuTempHot')))
    set('GpuTempBar', clamp((gpuT - 25) / 75 * 100, 1, 100))
    set('GpuTempSub', gpuLoad and string.format('Load %.0f%%', gpuLoad) or 'Core')
  elseif gpuLoad then
    set('GpuLabel', 'GPU load')
    set('GpuTempText', string.format('%.0f%%', gpuLoad))
    set('GpuTempColor', stateColor(gpuLoad, var('LoadWarm'), var('LoadHot')))
    set('GpuTempBar', clamp(gpuLoad, 1, 100))
    set('GpuTempSub', gpuIntegrated and 'Integrated graphics' or 'No temp sensor')
  else
    set('GpuLabel', 'GPU')
    set('GpuTempText', '--'); set('GpuTempColor', SKIN:GetVariable('TextLow')); set('GpuTempBar', 1)
    set('GpuTempSub', 'No GPU sensor')
  end

  -- Fans: prefer RPM sensors, skip headers that never spun; fall back to duty %.
  local list = {}
  for _, f in ipairs(fans) do if (fanPeak[f.sid] or 0) > 0 then list[#list+1] = f end end
  if #list == 0 then list = fans end
  local maxRpm = var('FanMaxRPM')
  for i = 1, 3 do
    local f = list[i]
    if f then
      local pct = clamp(f.v / maxRpm * 100, 0, 100)
      set('Fan'..i..'Name', f.name)
      set('Fan'..i..'Text', f.v < 1 and 'idle' or commas(f.v) .. ' rpm')
      set('Fan'..i..'Bar', math.max(pct, 1))
      set('Fan'..i..'Color', pct >= 90 and SKIN:GetVariable('ColorHot') or pct >= 70 and SKIN:GetVariable('ColorWarm') or SKIN:GetVariable('ColorCool'))
    elseif #list == 0 and controls[i] then
      local c = controls[i]
      set('Fan'..i..'Name', c.name)
      set('Fan'..i..'Text', string.format('%.0f%%', c.v))
      set('Fan'..i..'Bar', math.max(c.v, 1))
      set('Fan'..i..'Color', SKIN:GetVariable('ColorCool'))
    else
      set('Fan'..i..'Name', (i == 1 and #list == 0 and #controls == 0) and 'No fan sensors reported' or '')
      set('Fan'..i..'Text', ''); set('Fan'..i..'Bar', 0.01); set('Fan'..i..'Color', SKIN:GetVariable('Track'))
    end
  end
  local shown = math.min(#list > 0 and #list or #controls, 3)
  setFanRows(shown)
end

function SensorsOffline()
  sensorsOnline = false
  setFanRows(1)   -- one row for the 'start LibreHardwareMonitor' hint
  local low = SKIN:GetVariable('TextLow')
  for _, k in ipairs({'CpuTemp', 'GpuTemp'}) do
    set(k..'Text', '--'); set(k..'Color', low); set(k..'Bar', 1); set(k..'Sub', 'No sensor data')
  end
  set('Fan1Name', 'Start LibreHardwareMonitor (web server :' .. SKIN:GetVariable('LHMPort') .. ')')
  for i = 1, 3 do
    if i > 1 then set('Fan'..i..'Name', '') end
    set('Fan'..i..'Text', ''); set('Fan'..i..'Bar', 0.01); set('Fan'..i..'Color', SKIN:GetVariable('Track'))
  end
end

-- ---------------------------------------------------------------- every second
function Initialize()
  DEG, DOT = SKIN:GetVariable('SymDeg'), SKIN:GetVariable('SymDot')
  DOWN, UP, ELL = SKIN:GetVariable('SymDown'), SKIN:GetVariable('SymUp'), SKIN:GetVariable('SymEll')
  SensorsOffline()
  WeatherOffline()
  set('WxCond', 'Loading weather' .. ELL); set('WxLine', '')
end

function Update()
  if FitScale() then SKIN:Bang('!UpdateMeter', '*'); SKIN:Bang('!Redraw') end
  fitPosition()
  -- clock
  local t = os.date('*t')
  local h = t.hour
  if var('ClockHours') == 12 then
    set('AmPm', h < 12 and 'AM' or 'PM')
    h = h % 12; if h == 0 then h = 12 end
    set('Clock', string.format('%d:%02d', h, t.min))
  else
    set('AmPm', '')
    set('Clock', string.format('%02d:%02d', h, t.min))
  end
  set('SecBar', math.max(t.sec / 59 * 100, 0.5))

  -- memory
  local ram = SKIN:GetMeasure('MeasureRAM')
  local ramPct = ram:GetRelativeValue() * 100
  set('RamText', string.format('%.0f%%', ramPct))
  set('RamColor', stateColor(ramPct, var('RamWarm'), var('RamHot')))
  set('RamBar', clamp(ramPct, 1, 100))
  set('RamSub', string.format('%.1f of %.0f GB', ram:GetValue() / 1073741824, ram:GetMaxValue() / 1073741824))

  -- cpu load
  local load = SKIN:GetMeasure('MeasureCPU'):GetValue()
  set('LoadText', string.format('%.0f%%', load))
  set('LoadColor', stateColor(load, var('LoadWarm'), var('LoadHot')))
  set('LoadBar', clamp(load, 1, 100))

  -- footer
  local disk = SKIN:GetMeasure('MeasureDisk'):GetRelativeValue() * 100
  set('DiskText', string.format('%.0f%%', disk))
  set('DiskColor', stateColor(disk, var('DiskWarm'), var('DiskHot')))

  local status = SKIN:GetMeasure('MeasureBatteryStatus'):GetValue()
  if status == 0 then
    set('BattText', 'AC'); set('BattColor', SKIN:GetVariable('TextHi'))
  else
    local b = SKIN:GetMeasure('MeasureBattery'):GetValue()
    local ac = SKIN:GetMeasure('MeasureACLine'):GetValue() == 1
    set('BattText', string.format('%.0f%%', b) .. (ac and ' AC' or ''))
    set('BattColor', ac and SKIN:GetVariable('ColorOk') or (b <= 15 and SKIN:GetVariable('ColorHot') or b <= 30 and SKIN:GetVariable('ColorWarm') or SKIN:GetVariable('TextHi')))
  end

  set('NetDown', rate(SKIN:GetMeasure('MeasureNetIn'):GetValue()))
  set('NetUp', rate(SKIN:GetMeasure('MeasureNetOut'):GetValue()))

  local up = SKIN:GetMeasure('MeasureUptime'):GetValue()
  local d, hh = math.floor(up / 86400), math.floor(up % 86400 / 3600)
  set('UpText', d > 0 and string.format('%dd %dh', d, hh) or string.format('%dh %dm', hh, math.floor(up % 3600 / 60)))
  UpdateSun()
  ticks = ticks + 1
  if ticks % 3 == 1 then ReadTop() end
  if ticks == 3 then SyncStartupMenu() end
  return 0
end

-- ---------------------------------------------------------------- daylight curve
-- Solar elevation (degrees) at a Unix time, low-precision almanac formula (about 1 min accuracy).
local function sunElevation(unix, lat, lon)
  local jd = (unix - 946728000) / 86400                  -- days since 2000-01-01 12:00 UTC
  local g = math.rad((357.529 + 0.98560028 * jd) % 360)
  local q = (280.459 + 0.98564736 * jd) % 360
  local L = math.rad(q + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g))
  local e = math.rad(23.439 - 0.00000036 * jd)
  local ra = math.atan2(math.cos(e) * math.sin(L), math.cos(L))
  local dec = math.asin(math.sin(e) * math.sin(L))
  local gmst = (18.697374558 + 24.06570982441908 * jd) % 24
  local ha = math.rad(gmst * 15 + lon) - ra
  local la = math.rad(lat)
  return math.deg(math.asin(math.sin(la) * math.sin(dec) + math.cos(la) * math.cos(dec) * math.cos(ha)))
end

local BANDS = { -- lower bound, name
  { 6, 'day' }, { -4, 'gold' }, { -6, 'blue' }, { -90, 'night' },
}
local function band(el) for _, b in ipairs(BANDS) do if el >= b[1] then return b[2] end end end

local Sun = { day = nil }
function RebuildSun() Sun.day = nil end   -- the curve is redrawn at the new size on the next update

local function utcOffset(t)
  local l, u = os.date('*t', t), os.date('!*t', t)
  l.isdst = false
  return os.time(l) - os.time(u)
end

local function clockText(unix)
  local t = os.date('*t', unix)
  if var('ClockHours') == 12 then
    local h = t.hour % 12; if h == 0 then h = 12 end
    return string.format('%d:%02d', h, t.min)
  end
  return string.format('%02d:%02d', t.hour, t.min)
end

local function sunY(el)
  local base, amp = var('SunBase'), var('SunAmp')
  if el >= 0 then return base - el / Sun.peak * amp end
  return base + math.min(-el * 1.2, 10)
end

local function sunX(unix)
  return (unix - Sun.t0) / (Sun.t1 - Sun.t0) * var('SunW')
end

local function buildSunDay()
  local lat, lon = var('Lat'), var('Lon')
  local now = os.time()
  local d = os.date('*t', now)
  local midnight = os.time({ year = d.year, month = d.month, day = d.day, hour = 0, min = 0, sec = 0 })
  Sun.day = d.yday
  -- events: crossings of 6, -0.833, -4, -6 degrees, scanning every minute
  local ev, prev = {}, sunElevation(midnight, lat, lon)
  Sun.peak = 1
  for m = 1, 1440 do
    local t = midnight + m * 60
    local el = sunElevation(t, lat, lon)
    if el > Sun.peak then Sun.peak = el end
    for _, a in ipairs({ 6, -0.833, -4, -6 }) do
      if (prev - a) * (el - a) < 0 then ev[#ev + 1] = { a = a, t = t, up = el > prev } end
    end
    prev = el
  end
  local function find(a, up) for _, e in ipairs(ev) do if e.a == a and e.up == up then return e.t end end end
  Sun.blueAM, Sun.goldAM, Sun.rise, Sun.goldEndAM = find(-6, true), find(-4, true), find(-0.833, true), find(6, true)
  Sun.goldPM, Sun.set, Sun.bluePM, Sun.night = find(6, false), find(-0.833, false), find(-4, false), find(-6, false)
  if not (Sun.rise and Sun.set) then Sun.ok = false; return end -- polar day/night: hide curve
  Sun.ok = true
  Sun.t0, Sun.t1 = Sun.rise - 80 * 60, Sun.set + 80 * 60

  -- curve, split into colored segments by light band
  local segs, cur = {}, nil
  for t = Sun.t0, Sun.t1, 300 do
    local el = sunElevation(t, lat, lon)
    local b = band(el)
    local pt = string.format('%.1f,%.1f', sunX(t) * scale, sunY(el) * scale)
    if not cur or cur.b ~= b then
      if cur then cur.pts[#cur.pts + 1] = pt end   -- share the boundary point
      cur = { b = b, pts = { pt } }
      segs[#segs + 1] = cur
    else
      cur.pts[#cur.pts + 1] = pt
    end
  end
  local colors = {
    day = SKIN:GetVariable('TextMid'), gold = SKIN:GetVariable('ColorGold'),
    blue = SKIN:GetVariable('ColorBlue'), night = SKIN:GetVariable('ColorBlue') .. ',90',
  }
  local widths = { day = 2, gold = 3.5, blue = 3.5, night = 2 }
  for i = 1, 9 do
    local s = segs[i]
    if s and #s.pts >= 2 then
      set('Seg' .. i .. 'Path', s.pts[1] .. ' | LineTo ' .. table.concat(s.pts, ' | LineTo ', 2))
      set('Seg' .. i .. 'Color', colors[s.b]); set('Seg' .. i .. 'Width', widths[s.b])
    else
      set('Seg' .. i .. 'Path', '0,0 | LineTo 0,0'); set('Seg' .. i .. 'Color', '0,0,0,0'); set('Seg' .. i .. 'Width', 0)
    end
  end
  set('SunRiseX', sunX(Sun.rise)); set('SunSetX', sunX(Sun.set))
  set('SunRiseText', clockText(Sun.rise)); set('SunSetText', clockText(Sun.set))
  local function tt(x) return x and clockText(x) or '--' end
  set('SunBlueAM', tt(Sun.blueAM)); set('SunGoldAM', tt(Sun.goldAM)); set('SunRise', tt(Sun.rise))
  set('SunGoldPM', tt(Sun.goldPM)); set('SunSet', tt(Sun.set)); set('SunBluePM', tt(Sun.bluePM))
end

local function untilText(sec)
  local m = math.floor(sec / 60 + 0.5)
  if m < 60 then return string.format('in %d min', m) end
  return string.format('in %dh %02dm', math.floor(m / 60), m % 60)
end

function UpdateSun()
  local now = os.time()
  if Sun.day ~= os.date('*t', now).yday then buildSunDay() end
  if not Sun.ok then set('SunNext', ''); set('SunDotAlpha', 0); set('SunGlowAlpha', 0); return end
  local el = sunElevation(now, var('Lat'), var('Lon'))
  if now >= Sun.t0 and now <= Sun.t1 then
    set('SunDotX', sunX(now)); set('SunDotY', sunY(el)); set('SunDotAlpha', 255); set('SunGlowAlpha', 64)
  else
    set('SunDotAlpha', 0); set('SunGlowAlpha', 0)
  end
  set('SunDotColor', el >= -0.833 and SKIN:GetVariable('ColorSun') or SKIN:GetVariable('ColorBlue'))

  -- what's happening / what's next
  local gold, blue = SKIN:GetVariable('ColorGold'), SKIN:GetVariable('ColorBlue')
  local text, color
  local b = band(el)
  if b == 'gold' and now < (Sun.goldEndAM or 0) + 1 and now > (Sun.goldAM or 0) then
    text, color = 'Golden hour until ' .. clockText(Sun.goldEndAM), gold
  elseif b == 'gold' then
    text, color = 'Golden hour until ' .. clockText(Sun.bluePM), gold
  elseif b == 'blue' and now < Sun.rise then
    text, color = 'Blue hour until ' .. clockText(Sun.goldAM), blue
  elseif b == 'blue' then
    text, color = 'Blue hour until ' .. clockText(Sun.night), blue
  elseif now < (Sun.blueAM or Sun.rise) then
    text, color = 'Blue hour ' .. untilText((Sun.blueAM or Sun.rise) - now), blue
  elseif now < Sun.goldPM then
    text, color = 'Golden hour ' .. untilText(Sun.goldPM - now), gold
  else
    text, color = 'Sunrise tomorrow ' .. clockText(Sun.rise + 86400), SKIN:GetVariable('TextMid')
  end
  set('SunNext', text); set('SunNextColor', color)
end

-- ---------------------------------------------------------------- top processes
-- The installer's helper (top.ps1) writes %ProgramData%\RodriPort\top.txt every 3 seconds.
local function clearProcs(msg)
  for k = 1, 5 do
    set('Proc'..k..'Name', k == 1 and msg or ''); set('Proc'..k..'Cpu', ''); set('Proc'..k..'Ram', '')
  end
  set('ProcTotCpu', ''); set('ProcTotRam', '')
end

function ReadTop()
  if var('ShowProcesses') ~= 1 then return end
  local path = (os.getenv('ProgramData') or 'C:\\ProgramData') .. '\\RodriPort\\top.txt'
  local f = io.open(path, 'r')
  if not f then return clearProcs('Process list needs the RodriPort installer') end
  local stamp, rows, sum = nil, {}, nil
  for line in f:lines() do
    local tag, a, b, c = line:match('^(%a)|([^|]*)|?([^|]*)|?([^|]*)')
    if tag == 'T' then stamp = tonumber(a)
    elseif tag == 'P' then rows[#rows + 1] = { name = a, cpu = tonumber(b) or 0, ram = tonumber(c) or 0 }
    elseif tag == 'S' then sum = { cpu = tonumber(a) or 0, ram = tonumber(b) or 0 } end
  end
  f:close()
  if not stamp or os.time() - stamp > 20 then return clearProcs('Waiting for process data' .. ELL) end
  for k = 1, 5 do
    local r = rows[k]
    if r then
      local name = #r.name > 26 and (r.name:sub(1, 25) .. ELL) or r.name
      set('Proc'..k..'Name', name)
      set('Proc'..k..'Cpu', string.format('%.1f%%', r.cpu))
      set('Proc'..k..'Ram', string.format('%.1f%%', r.ram))
      set('Proc'..k..'CpuColor', r.cpu >= 1 and stateColor(r.cpu, 25, 50) or SKIN:GetVariable('TextHi'))
    else
      set('Proc'..k..'Name', ''); set('Proc'..k..'Cpu', ''); set('Proc'..k..'Ram', '')
    end
  end
  if sum then
    set('ProcTotCpu', string.format('%.1f%%', sum.cpu)); set('ProcTotRam', string.format('%.1f%%', sum.ram))
  end
end

-- ---------------------------------------------------------------- right-click menu toggles
local MENU_START_ON  = 'Start with Windows: on (click to turn off)'
local MENU_START_OFF = 'Start with Windows: off (click to turn on)'

local function startupOn()
  return SKIN:GetMeasure('MeasureStartupReg'):GetStringValue() ~= ''
end

-- Keeps the menu text in step with the real setting; the menu is read when the skin loads.
function SyncStartupMenu()
  local want = startupOn() and MENU_START_ON or MENU_START_OFF
  if want ~= SKIN:GetVariable('MenuStartup') then
    SKIN:Bang('!WriteKeyValue', 'Variables', 'MenuStartup', want, SKIN:GetVariable('CURRENTPATH') .. '@Resources\\Variables.inc')
    SKIN:Bang('!Refresh')
  end
end

function ToggleStartup()
  SKIN:Bang('!SetVariable', 'StartupNext', startupOn() and 'off' or 'on')
  SKIN:Bang('!UpdateMeasure', 'MeasureStartupCmd')
  SKIN:Bang('!CommandMeasure', 'MeasureStartupCmd', 'Run')
end

function ToggleProcesses()
  local show = var('ShowProcesses') == 1 and 0 or 1
  local file = SKIN:GetVariable('CURRENTPATH') .. '@Resources\\Variables.inc'
  SKIN:Bang('!WriteKeyValue', 'Variables', 'ShowProcesses', tostring(show), file)
  SKIN:Bang('!WriteKeyValue', 'Variables', 'MenuProcesses',
    show == 1 and 'Processes: shown (click to hide)' or 'Processes: hidden (click to show)', file)
  SKIN:Bang('!Refresh')
end
