local application = require("hs.application")
local hotkey = require("hs.hotkey")
local alert = require("hs.alert")

-- disable spotlight for name search
application.enableSpotlightForNameSearches(false)

-- hyper
local hyper = { "alt" }

-- this part is for open or focus app windows
local key2App = {
    ["0"] = "com.apple.systempreferences",
    ["1"] = "com.apple.ActivityMonitor",
    ["2"] = "com.apple.iBooksX",
    ["3"] = "com.apple.calculator",
    ["4"] = "com.apple.Dictionary",
    ["5"] = "com.apple.Notes",
    ["6"] = "com.apple.finder",
    ["7"] = "com.apple.Preview",
    ["9"] = "com.apple.reminders",
    a = "com.google.android.studio",
    b = "com.google.Chrome",          -- b for Browser
    c = "xyz.chatboxapp.app",        --c for chatbox
    -- d = "com.alibaba.DingTalkMac",    -- d for DingTalk
    e = "com.microsoft.VSCode",       -- e for Editor
    f = "is.follow",                  -- f for folo
    -- g used --center babe
    -- h 用作序列前缀键，见文件末尾 option+h+h / option+h+o
    i = "com.jetbrains.intellij",     -- i for IDEA
    -- j = "Spotify",
    -- k = "",
    l = 'io.github.clash-verge-rev.clash-verge-rev',
    m = "com.apple.Music",     -- m for Music
    n = "com.prect.NavicatPremium15", -- n for Navicat Premium
    o = "com.microsoft.onenote.mac",  -- o for OneNote
    p = "com.jetbrains.pycharm",      -- p for PyCharm
    q = "com.tencent.qq",             -- q for QQ
    r = "com.mrrss.app",            -- r for rss
    s = "com.apple.stocks",           -- s for safari
    t = "com.tdesktop.Telegram", -- t for Telegram
    -- u∫
    v = "com.colliderli.iina",   -- v for VideoPlayer
    w = "com.tencent.xinWeChat", -- w for WeChat
    x = "com.apple.dt.Xcode",
    -- y = 'Dictionary',
    z = "com.googlecode.iterm2", -- z for iTerm2
}

-- 所有 option+字母 快捷键，前缀模式激活时需要整体暂停，避免同一组合被触发两次
local appHotkeys = {}
for key, appBundleID in pairs(key2App) do
	appHotkeys[#appHotkeys + 1] = hotkey.bind(hyper, key, function()
		--application.launchOrFocus(app)
		toggle_application(appBundleID)
		--hs.grid.set(hs.window.focusedWindow(), gomiddle)
	end)
end

-- -----------------------------------------------------------------------
-- 序列快捷键：先按 option+h 进入前缀模式，再按第二个键
--   option+h+h  -> 调出/隐藏 DeepSeek Harness
--   option+h+o  -> 调出/隐藏 DevEco-Studio
--   2 秒内无第二键或按 esc 则退出前缀模式
-- -----------------------------------------------------------------------
local dshBundleID = "com.deepseek.dsh"
local devEcoBundleID = "com.huawei.devecostudio.ds"
local sequenceTimeout = 2

local appSequence = hs.hotkey.modal.new()
local sequenceTimer
local sequenceTrigger
local sequenceReenableTimer
local sequenceAlertID
local sequenceActive = false

-- 前缀模式期间监听修饰键：一旦松开 option 就取消这次组合并立刻收起提示
local sequenceFlagsWatcher = hs.eventtap.new({
	hs.eventtap.event.types.flagsChanged,
}, function(event)
	if not sequenceActive then
		return false
	end
	if not event:getFlags().alt then
		appSequence:exit()
	end
	return false
end)

local function stopSequenceTimer()
	if sequenceTimer then
		sequenceTimer:stop()
		sequenceTimer = nil
	end
end

local function setAppHotkeysEnabled(enabled)
	for _, hk in ipairs(appHotkeys) do
		if enabled then
			hk:enable()
		else
			hk:disable()
		end
	end
end

local function runSequence(bundleID)
	return function()
		appSequence:exit()
		toggle_application(bundleID)
	end
end

function appSequence:entered()
	if sequenceReenableTimer then
		sequenceReenableTimer:stop()
		sequenceReenableTimer = nil
	end
	setAppHotkeysEnabled(false)
	if sequenceTrigger then
		sequenceTrigger:disable()
	end
	-- 竖排提示；记下 uuid，按下第二个键时立即关闭
	sequenceAlertID = alert.show("⌥H\nh  →  DeepSeek Harness\no  →  DevEco-Studio", nil, nil, sequenceTimeout)
	sequenceActive = true
	sequenceFlagsWatcher:start()
	stopSequenceTimer()
	sequenceTimer = hs.timer.doAfter(sequenceTimeout, function()
		sequenceTimer = nil
		appSequence:exit()
	end)
end

function appSequence:exited()
	stopSequenceTimer()
	sequenceActive = false
	sequenceFlagsWatcher:stop()
	if sequenceAlertID then
		alert.closeSpecific(sequenceAlertID, 0)
		sequenceAlertID = nil
	end
	-- 延迟恢复所有 option+字母 快捷键：同一次按键事件在退出前缀模式后
	-- 仍可能派发给这些 hotkey，立即恢复会有额外一次误触发
	if sequenceReenableTimer then
		sequenceReenableTimer:stop()
	end
	sequenceReenableTimer = hs.timer.doAfter(0.05, function()
		sequenceReenableTimer = nil
		setAppHotkeysEnabled(true)
		if sequenceTrigger then
			sequenceTrigger:enable()
		end
	end)
end

-- 第二个键：需要按住 option 时按下；松开 option 会取消前缀模式
appSequence:bind({ "alt" }, "h", runSequence(dshBundleID))
appSequence:bind({ "alt" }, "o", runSequence(devEcoBundleID))
appSequence:bind({}, "escape", function() appSequence:exit() end)
appSequence:bind({ "alt" }, "escape", function() appSequence:exit() end)

-- option+h 作为前缀键：进入前缀模式后才能按 h / o
sequenceTrigger = hotkey.bind({ "alt" }, "h", function()
	appSequence:enter()
end)

-- Toggle application focus
function toggle_application(_appBundleId)
	-- finds a running applications
	local app = application.get(_appBundleId)
	print("---toggle application:" .. _appBundleId)
	if not app then
		-- application not running, launch app
		-- alert.show("not appBundleId : ".._appBundleId)
		application.launchOrFocusByBundleID(_appBundleId)
		return
	end
	-- application running, toggle hide/unhide
	local mainwin = app:mainWindow()
	-- confirm app name, usually application name is in left-top corner besides apple icon.
	-- alert.show("pid:"..tostring(app:pid()).."-bundleId:"..tostring(app:bundleID()).."-name:"..app:name())
	if mainwin then
		local isAppFront = app:isFrontmost()
		print("toggle_application isAppFront:" .. tostring(isAppFront))
		if isAppFront then
			-- toggle_window(app, mainwin)
			app:hide()
		else
			app:unhide()
			app:activate(true)
			mainwin:focus()
		end
	else
		print("toggle_application mainwind null")
		-- ctrl-w close app
		application.launchOrFocusByBundleID(_appBundleId)
		app:unhide()
		app:activate(true)
	end
end

-- switcher table
-- key: app:name()
-- value: switcher
local switcherTable = {}
local filterTable = {}

function getAppWindowFilter(appName)
	local appFilter = filterTable[appName]
	if appFilter then
		print("window filter exist")
	else
		print("create filter:" .. appName)
		appFilter = hs.window.filter.new(appName):setAppFilter(appName, {
			visible = true,
			currentSpace = nil,
		})
		filterTable[appName] = appFilter
	end
	return appFilter
end

function getAppSwitcherInstance(appName)
	local appSwitcher = switcherTable[appName]
	if appSwitcher then
		print("appSwitcher exist")
	else
		print("create appSwitcher")
		local windowSwitcher = hs.window.switcher.new(getAppWindowFilter(appName))
		switcherTable[appName] = windowSwitcher
		appSwitcher = windowSwitcher
	end
	return appSwitcher
end

function toggle_window(app, mainwin)
	local allWindows = app:allWindows()
	for index, value in ipairs(allWindows) do
		print("allWindow index:" .. tostring(index))
		if value then
			print("allWindow window:" .. tostring(value:title()))
		end
	end

	local appFilter = getAppWindowFilter(app:name())
	local appFilterWindows = appFilter:getWindows()
	for index, value in ipairs(appFilterWindows) do
		print("appWindowFilter index:" .. tostring(index))
		if value then
			print("appWindowFilter window:" .. tostring(value:title()))
		end
	end

	local windowSpaces = hs.spaces.windowSpaces(mainwin:id())
	for index in ipairs(windowSpaces) do
		print("space index:" .. tostring(index))
	end

	print("toggle_window mainWindow:" .. mainwin:title())
	print("toggle_window size:" .. tostring(#allWindows))
	print("toggle_window appName:" .. app:name())
	if #allWindows > 1 then
		local appSwitcher = getAppSwitcherInstance(app:name())
		appSwitcher:next()
	else
		app:hide()
	end
end
