-- -----------------------------------------------------------------------
-- 通用「前缀键 + 第二键」快捷键引擎
--
-- 用法（配置见 toggle-application.lua）：
--   local sequence = prefixSequence.new({
--       sequences = {
--           h = { h = "com.a", o = "com.b", ["*"] = "com.c" },  -- 第二键 h/o；"*" 为任意未配置键的兜底
--           d = { d = "com.d", c = "com.e" },
--       },
--       mods = { "alt" },          -- 前缀键的修饰键，默认 {"alt"}
--       timeout = 2,               -- 前缀模式超时秒数，默认 2
--       onTrigger = function(bundleID, prefixKey) ... end,
--       pauseHotkeys = appHotkeys, -- 前缀模式期间临时暂停的其它 hotkey
--   })
--
-- 行为：按住 option 按前缀键（如 h）进入前缀模式 → 再按第二键（如 o）触发对应应用；
--       松开 option / 按 esc / 超时 / 按了未配置且没有兜底的键，则退出前缀模式。
-- -----------------------------------------------------------------------

local hotkey = require("hs.hotkey")
local eventtap = require("hs.eventtap")
local alert = require("hs.alert")
local timer = require("hs.timer")
local keycodes = require("hs.keycodes")
local application = require("hs.application")

local prefixSequence = {}

local ESCAPE_KEYCODE = 53

-- 必须有修饰键被按下（mods 为空时视为始终满足）
local function requiredModsHeld(flags, mods)
	for _, mod in ipairs(mods) do
		if not flags[mod] then
			return false
		end
	end
	return true
end

local function setHotkeysEnabled(hotkeys, enabled)
	for _, hk in ipairs(hotkeys) do
		if enabled then
			hk:enable()
		else
			hk:disable()
		end
	end
end

--- 创建一套前缀序列绑定
-- 返回实例，调用方需要保留引用（hotkey/eventtap 依赖它保持存活）
function prefixSequence.new(opts)
	local sequences = opts.sequences or {}
	local mods = opts.mods or { "alt" }
	local timeout = opts.timeout or 2
	local onTrigger = opts.onTrigger or function() end
	local pauseHotkeys = opts.pauseHotkeys or {}

	local instance = { active = false, prefixKey = nil }
	local prefixHotkeys = {}
	local timerHandle
	local reenableTimer
	local alertID
	local tap

	local function stopTimer()
		if timerHandle then
			timerHandle:stop()
			timerHandle = nil
		end
	end

	local function allHotkeys()
		local list = {}
		for _, hk in ipairs(prefixHotkeys) do
			list[#list + 1] = hk
		end
		for _, hk in ipairs(pauseHotkeys) do
			list[#list + 1] = hk
		end
		return list
	end

	-- 提示条内容由配置生成：按键 → 应用名
	local function buildHint(prefixKey)
		local group = sequences[prefixKey] or {}
		local keys = {}
		for k in pairs(group) do
			if k ~= "*" then
				keys[#keys + 1] = k
			end
		end
		table.sort(keys)

		local lines = { "⌥" .. string.upper(prefixKey) }
		for _, k in ipairs(keys) do
			lines[#lines + 1] = string.format("%s  →  %s", k, application.nameForBundleID(group[k]) or group[k])
		end
		if group["*"] then
			lines[#lines + 1] = string.format("其他键  →  %s", application.nameForBundleID(group["*"]) or group["*"])
		end
		return table.concat(lines, "\n")
	end

	local exit

	local function enter(prefixKey)
		if instance.active then
			return
		end
		if reenableTimer then
			reenableTimer:stop()
			reenableTimer = nil
		end
		instance.active = true
		instance.prefixKey = prefixKey
		setHotkeysEnabled(allHotkeys(), false)
		alertID = alert.show(buildHint(prefixKey), nil, nil, timeout)
		tap:start()
		stopTimer()
		timerHandle = timer.doAfter(timeout, function()
			timerHandle = nil
			exit()
		end)
	end

	exit = function()
		if not instance.active then
			return
		end
		instance.active = false
		instance.prefixKey = nil
		stopTimer()
		tap:stop()
		if alertID then
			alert.closeSpecific(alertID, 0)
			alertID = nil
		end
		-- 延迟恢复快捷键：同一次按键事件在退出前缀模式后仍可能派发给这些 hotkey，
		-- 立即恢复会多触发一次
		if reenableTimer then
			reenableTimer:stop()
		end
		reenableTimer = timer.doAfter(0.05, function()
			reenableTimer = nil
			setHotkeysEnabled(allHotkeys(), true)
		end)
	end

	tap = eventtap.new({
		eventtap.event.types.keyDown,
		eventtap.event.types.flagsChanged,
	}, function(event)
		if not instance.active then
			return false
		end

		-- 松开修饰键：取消这次组合
		if event:getType() == eventtap.event.types.flagsChanged then
			if not requiredModsHeld(event:getFlags(), mods) then
				exit()
			end
			return false
		end

		-- esc：取消
		if event:getKeyCode() == ESCAPE_KEYCODE then
			exit()
			return true
		end

		local group = sequences[instance.prefixKey] or {}
		local keyName = keycodes.map[event:getKeyCode()]
		local bundleID = (keyName and group[keyName]) or group["*"]
		if bundleID then
			local prefixKey = instance.prefixKey
			exit()
			onTrigger(bundleID, prefixKey)
			return true
		end

		-- 未配置且没有兜底的键：退出前缀模式，按键继续传递
		exit()
		return false
	end)

	for prefixKey in pairs(sequences) do
		prefixHotkeys[#prefixHotkeys + 1] = hotkey.bind(mods, prefixKey, function()
			enter(prefixKey)
		end)
	end

	-- 暴露给测试/调试
	instance.enter = enter
	instance.exit = exit
	instance.hotkeys = prefixHotkeys

	return instance
end

return prefixSequence
