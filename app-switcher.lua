-- -----------------------------------------------------------------------
-- 应用切换核心实现（快捷键绑定在 toggle-application.lua）
--
-- 触发方式：option + 字母
-- 规则：
--   1. 应用未运行                  -> 启动并聚焦
--   2. 应用已在前台，只有一个窗口   -> 隐藏
--   3. 应用已在前台，有多个窗口     -> 切到下一个窗口（按窗口创建顺序循环）
--   4. 应用在后台                   -> 聚焦该应用；多窗口时回到它上次聚焦的窗口
-- -----------------------------------------------------------------------

local application = require("hs.application")
local window = require("hs.window")

local appSwitcher = {}

-- 每个应用的窗口顺序：首次见到时按窗口 id 排序，之后只做增删。
-- 规则 3 依赖这个稳定顺序；如果直接用实时 z-order，「下一个窗口」会在
-- 相邻两个窗口之间来回跳（被聚焦的窗口总是排到最前）
local windowOrder = {}

-- 取应用的标准窗口（包含最小化窗口），顺序稳定
local function getAppWindows(app)
	local bundleID = app:bundleID()
	local byID = {}
	for _, win in ipairs(app:allWindows()) do
		local id = win:isStandard() and win:id()
		if id then
			byID[id] = win
		end
	end

	local order = windowOrder[bundleID] or {}
	local kept, windows = {}, {}
	for _, id in ipairs(order) do
		if byID[id] then
			kept[#kept + 1] = id
			windows[#windows + 1] = byID[id]
			byID[id] = nil
		end
	end
	-- 新出现的窗口接到末尾，按 id 排序保证顺序确定
	local added = {}
	for id in pairs(byID) do
		added[#added + 1] = id
	end
	table.sort(added)
	for _, id in ipairs(added) do
		kept[#kept + 1] = id
		windows[#windows + 1] = byID[id]
	end
	windowOrder[bundleID] = kept

	return windows
end

-- 聚焦某个窗口：先还原隐藏/最小化状态，再激活应用并聚焦窗口
local function focusAppWindow(app, win)
	app:unhide()
	if win:isMinimized() then
		win:unminimize()
	end
	app:activate(true)
	win:focus()
	-- 同一应用内切换窗口时，设置 AXMain 有时不会改变叠放顺序，显式 AXRaise 兜底
	local ok, axWin = pcall(hs.axuielement.windowElement, win)
	if ok and axWin then
		pcall(axWin.performAction, axWin, "AXRaise")
	end
end

-- 规则 3：当前窗口在稳定顺序中的下一个窗口（到末尾后回到第一个）
local function nextWindow(app, windows)
	local current = window.focusedWindow() or app:focusedWindow()
	local index = 0
	if current then
		local currentID = current:id()
		for i, win in ipairs(windows) do
			if win:id() == currentID then
				index = i
				break
			end
		end
	end
	return windows[index % #windows + 1]
end

function appSwitcher.toggle(bundleID)
	local app = application.get(bundleID)

	-- 1. 未运行：启动并聚焦
	if not app then
		-- 应用已退出，清掉它的窗口顺序记录，避免 windowOrder 残留旧应用的 key
		windowOrder[bundleID] = nil
		application.launchOrFocusByBundleID(bundleID)
		return
	end

	local windows = getAppWindows(app)

	-- 4. 在后台：聚焦；多窗口时回到上次聚焦的窗口（应用自身的 AX 焦点窗口）
	if not app:isFrontmost() then
		local target
		if #windows > 1 then
			target = app:focusedWindow()
		end
		target = target or app:mainWindow() or windows[1]
		if target then
			focusAppWindow(app, target)
		else
			-- 运行中但没有任何窗口：重新激活，让应用按需新建窗口
			application.launchOrFocusByBundleID(bundleID)
		end
		return
	end

	-- 2. 前台且没有多个窗口：隐藏
	if #windows < 2 then
		app:hide()
		return
	end

	-- 3. 前台且多窗口：切到下一个窗口
	focusAppWindow(app, nextWindow(app, windows))
end

return appSwitcher
