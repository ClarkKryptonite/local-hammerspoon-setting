-- -----------------------------------------------------------------------
-- 应用切换快捷键配置
--   option + 字母      -> 切换 key2App 中对应的应用
--   option + 前缀键 + 第二键 -> 切换 prefixSequences 中配置的应用
--
-- 切换逻辑在 app-switcher.lua，前缀序列引擎在 prefix-sequence.lua，
-- 这里只放「配置 + 绑定」
-- -----------------------------------------------------------------------

local application = require("hs.application")
local hotkey = require("hs.hotkey")
local appSwitcher = require("app-switcher")
local prefixSequence = require("prefix-sequence")

-- 按名字找应用时可能匹配到同名应用，关掉 spotlight 搜索
application.enableSpotlightForNameSearches(false)

local hyper = { "alt" }

-- -----------------------------------------------------------------------
-- 配置：option + 字母 对应的应用
-- -----------------------------------------------------------------------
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
	c = "xyz.chatboxapp.app",         -- c for Chatbox
	-- d = "com.alibaba.DingTalkMac",  -- d for DingTalk
	e = "com.microsoft.VSCode",       -- e for Editor
	f = "is.follow",                  -- f for folo
	-- g used --center babe
	i = "com.jetbrains.intellij",     -- i for IDEA
	-- j = "Spotify",
	-- k = "",
	l = "io.github.clash-verge-rev.clash-verge-rev",
	m = "com.apple.Music",            -- m for Music
	n = "com.prect.NavicatPremium15", -- n for Navicat Premium
	o = "com.microsoft.onenote.mac",  -- o for OneNote
	p = "com.jetbrains.pycharm",      -- p for PyCharm
	q = "com.tencent.qq",             -- q for QQ
	r = "com.mrrss.app",              -- r for RSS
	s = "com.apple.stocks",           -- s for Stocks
	t = "com.tdesktop.Telegram",      -- t for Telegram
	v = "com.colliderli.iina",        -- v for VideoPlayer
	w = "com.tencent.xinWeChat",      -- w for WeChat
	x = "com.apple.dt.Xcode",         -- x for Xcode
	z = "com.googlecode.iterm2",      -- z for iTerm2
}

-- -----------------------------------------------------------------------
-- 配置：option + 前缀键 + 第二键 对应的应用
--   结构：{ [前缀键] = { [第二键] = bundleID, ["*"] = bundleID } }
--   - 按住 option 按前缀键进入前缀模式，再按第二键触发对应应用
--   - "*" 是该前缀下「任意未配置键」的兜底；不写则按未配置键会直接退出
--   - 前缀键不要再出现在 key2App 里，否则 option+前缀键 会同时触发两个动作
-- -----------------------------------------------------------------------
local prefixSequences = {
	h = {
		h = "com.deepseek.dsh",
		o = "com.huawei.devecostudio.ds",
	},
	-- 示例：需要时取消注释
	-- d = {
	-- 	d = "com.alibaba.DingTalkMac",     -- d for DingTalk
	-- 	c = "com.apple.Dictionary",        -- c for Dictionary
	-- 	-- ["*"] = "com.apple.Dictionary", -- 任意其它键也打开词典
	-- },
}

-- -----------------------------------------------------------------------
-- 绑定：option + 字母
-- -----------------------------------------------------------------------
-- 前缀模式激活时需要整体暂停这些快捷键，避免同一组合被触发两次
local appHotkeys = {}
for key, appBundleID in pairs(key2App) do
	appHotkeys[#appHotkeys + 1] = hotkey.bind(hyper, key, function()
		appSwitcher.toggle(appBundleID)
	end)
end

-- -----------------------------------------------------------------------
-- 绑定：前缀序列（引擎见 prefix-sequence.lua）
-- -----------------------------------------------------------------------
-- 必须保留这个引用：引擎里的 hotkey/eventtap 依赖它保持存活
local prefixBindings = prefixSequence.new({
	sequences = prefixSequences,
	mods = hyper,
	timeout = 2,
	onTrigger = function(bundleID)
		appSwitcher.toggle(bundleID)
	end,
	pauseHotkeys = appHotkeys,
})
