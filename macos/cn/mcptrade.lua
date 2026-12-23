-- 沿用当前 PoB 的交易类、授权和限流器。调用方只能指定查询数据，不能传入 URL、凭据或请求头。
local M = {}
local dictionary
local function makeIndex()
	local list, translated = {}, {}
	local mods = LoadModule("Data/QueryMods")
	for _, kind in ipairs({"Explicit","Implicit","Corrupted"}) do
		for _, mod in pairs(mods[kind]) do
			translated[mod.tradeMod.text] = true
		end
	end
	for _, group in ipairs(require("Data.TradeSiteStats")) do
		for _, entry in ipairs(group.entries) do
			local record = {id=entry.id, type=group.id, text=entry.text, option=entry.option}
			if group.id == "pseudo" or translated[entry.text] then
				record.zh = CN.withLanguage("zh", CN.tradeMod, entry.text)
				record.tw = CN.withLanguage("tw", CN.tradeMod, entry.text)
			end
			list[#list+1] = record
		end
	end
	return list
end

function M.stats(args)
	dictionary = dictionary or makeIndex()
	local q, limit, offset = args.text:lower(), args.limit or 20, args.offset or 0
	local found, total = {}, 0
	for _, entry in ipairs(dictionary) do
		if (not args.type or entry.type == args.type) and
			(entry.id:find(q,1,true) or entry.text:lower():find(q,1,true) or
			(entry.zh and (entry.zh:find(q,1,true) or entry.tw:find(q,1,true)))) then
			total = total + 1
			if total > offset and #found < limit then found[#found+1] = entry end
		end
	end
	return {total=total, offset=offset, entries=found}
end

local function message(err)
	local code = tostring(err):match("Response code: (%d+)")
	if code == "401" or code == "403" or tostring(err):find("Authorization") then
		return "Sign in again through PoB Trade. Check the trade permission."
	elseif code == "429" then
		return "Trade rate limited. Retry later."
	elseif code == "400" or tostring(err):match("^%[ ") then
		return "Trade rejected the query. Check league, filters, stat IDs and sort."
	end
	return "PoB Trade request failed" .. (code and " (HTTP " .. code .. ")" or "") .. ". Check connectivity and authorization."
end

local function evaluate(b, slot, raw, data)
	local item = new("Item"):Item(raw)
	if not item.base or not b.itemsTab:IsItemValidForSlot(item, slot) then return {compatible=false} end
	local calculate = b.calcsTab:GetMiscCalculator()
	local after = calculate({repSlotName=slot, repItem=item})
	return {compatible=true, summary=data.summary(after)}
end

-- 只保留游戏属性的名称与值（含宝石等级和品质），不转发原始挂牌对象。
local function fields(entries)
	if not entries then return end
	local list = {}
	for _, attr in ipairs(entries) do
		local values = {}
		for _, pair in ipairs(attr.values or {}) do
			if type(pair[1]) == "string" or type(pair[1]) == "number" then values[#values+1] = pair[1] end
		end
		if type(attr.name) == "string" then list[#list+1] = {name=attr.name,values=values} end
	end
	return list
end

function M.start(job, args, data, json)
	local b = job.build
	local request = new("TradeQueryRequests"):TradeQueryRequests(b.itemsTab.tradeQuery.tradeQueryRequests.rateLimiter)
	job.request = request
	request.cnParseFailure = function() job.fail("Cannot read this trade result. Check the item type and retry.") end
	-- 异步回调只能交付给发起请求时的客户端和构筑。
	local function guarded(fn)
		return function(value, err)
			if not job.current() then return end
			if err and err ~= "No Matching Results Found" then return job.fail(message(err)) end
			if not pcall(fn, value) then job.fail("Unexpected PoB Trade response.") end
		end
	end
	if job.tool == "trade_leagues" then
		request:FetchLeagues("poe2", guarded(function(leagues)
			local results = {}
			for _, league in ipairs(leagues) do
				results[#results+1] = {id=league, zh=CN.withLanguage("zh",CN.tradeLeague,league),
					tw=CN.withLanguage("tw",CN.tradeLeague,league)}
			end
			job.finish({realm="poe2", leagues=results})
		end))
		return
	end
	local league, offset, limit = args.league, args.offset or 0, args.limit or 5
	if league:find("[/%c]") or league:match("^%s*$") or league == "." or league == ".." then
		return job.fail("Use a league ID returned by trade_leagues.")
	end
	if args.slot and not b.itemsTab.slots[args.slot] then return job.fail("Unknown slot. Use a Slot name from get_build items.") end
	local payload = json.encode({query=args.query, sort=args.sort or {price="asc"}})
	request:PerformSearch("poe2", league, payload, guarded(function(response)
		local results = {league=league, id=response.id, total=response.total or 0, offset=offset, items={}}
		if response.id then
			results.url = request:buildUrl(request.hostName .. "trade2/search", "poe2", league, response.id)
		end
		local ids = {}
		for i=offset+1, math.min(offset+limit, #(response.result or {})) do ids[#ids+1] = response.result[i] end
		if #ids == 0 then return job.finish(results) end
		request:FetchResults(ids, response.id, guarded(function(items)
			if args.slot then
				results.slot, results.before = args.slot, data.summary(b.calcsTab.mainOutput)
			end
			for _, entry in ipairs(items) do
				local record = {id=entry.id, indexed=entry.indexed, item=entry.item_string,
					properties=fields(entry.properties), requirements=fields(entry.requirements), stackSize=entry.stackSize,
					price={currency=entry.currency, amount=entry.amount, type=entry.priceType,
						zh=CN.withLanguage("zh",CN.tradeCurrency,entry.currency), tw=CN.withLanguage("tw",CN.tradeCurrency,entry.currency)}}
				if args.slot then
					local ok, preview = pcall(evaluate, b, args.slot, entry.item_string, data)
					record.preview = ok and preview or {error="Cannot evaluate this item."}
				end
				results.items[#results.items+1] = record
			end
			job.finish(results)
		end))
	end))
end
return M
