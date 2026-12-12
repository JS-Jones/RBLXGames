--!strict
--[[
	Lib.Kit.UI.Feed (Kit v2): the toast feed and chat broadcasts for Kit.Server.Announce (KitEvent Feed { key,
	params, chat, kind }). The words come from Content.Feed[key] (params fill {name}-style holes). A chat = true
	message also goes into the chat as a system line (TextChatService RBXGeneral). Client only.

	Feed.Start(ctx, settings?)   ctx = { client = Kit.UI.Client, content, fx = Kit.UI.Feedback?, theme? }
		settings = { chat = true, chatColor = "#FFD24A", toast = true }
	Feed.show(text, kind?)        a toast through ctx.fx (or a HudKit toast)
	Feed.chat(text, color?)       a system chat line
	Feed.text(key, params?): string?   the worded line (nil for an unknown key)
]]
local TextChatService = game:GetService("TextChatService")

type Map = { [string]: any }

local Feed = {}

local ctx: Map = {}
local S: Map = { chat = true, chatColor = "#FFD24A", toast = true }

function Feed.text(key: string, params: Map?): string?
	local words = ctx.content and ctx.content.Feed
	local t = words and words[key]
	if type(t) ~= "string" then
		return nil
	end
	local fmt = ctx.content.format
	return if fmt then fmt(t, params) else t
end

function Feed.show(text: string, kind: string?)
	local fx = ctx.fx
	if S.toast and fx and fx.toast then
		fx.toast(text, kind or "gold")
	end
end

local function escape(s: string): string
	return (string.gsub(string.gsub(string.gsub(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

function Feed.chat(text: string, color: string?)
	if not S.chat then
		return
	end
	task.spawn(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general and general:IsA("TextChannel") then
			pcall(function()
				general:DisplaySystemMessage(
					string.format('<font color="%s">%s</font>', color or S.chatColor, escape(text))
				)
			end)
		end
	end)
end

function Feed.Start(c: Map, settings: Map?)
	ctx = c
	for k, v in settings or {} do
		S[k] = v
	end
	local client = ctx.client
	if not client then
		return
	end
	client.on("Feed", function(p: Map)
		local text = Feed.text(tostring(p.key), p.params)
		if not text then
			return
		end
		Feed.show(text, p.kind)
		if p.chat then
			Feed.chat(text)
		end
	end)
end

return Feed
