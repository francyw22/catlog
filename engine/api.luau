--!nocheck
-- Roblox reflection data (core/io/apidump.json) indexed for fast lookups.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local M = { classes = {}, enums = {}, anyMethod = {}, anyEvent = {} }

function M.load(path)
	local dump = serde.decode("json", fs.readFile(path))
	for _, c in dump.Classes do
		local members, service, creatable = {}, false, true
		for _, tag in c.Tags or {} do
			if tag == "Service" then
				service = true
			elseif tag == "NotCreatable" then
				creatable = false
			end
		end
		for _, m in c.Members do
			members[m.Name] = m
			if m.MemberType == "Function" then
				M.anyMethod[m.Name] = M.anyMethod[m.Name] or m
			elseif m.MemberType == "Event" then
				M.anyEvent[m.Name] = M.anyEvent[m.Name] or m
			end
		end
		M.classes[c.Name] = { name = c.Name, super = c.Superclass, members = members, service = service, creatable = creatable }
	end
	for _, e in dump.Enums do
		local items, order = {}, {}
		for _, it in e.Items do
			items[it.Name] = it.Value
			order[#order + 1] = it.Name
		end
		M.enums[e.Name] = { items = items, order = order }
	end
end

local cache = {}
--- Member record of `class` (inherited ones included), or nil.
function M.member(class, name)
	local key = class .. "\0" .. name
	local hit = cache[key]
	if hit ~= nil then
		return hit or nil
	end
	local c = M.classes[class]
	while c do
		if c.members[name] then
			cache[key] = c.members[name]
			return c.members[name]
		end
		c = M.classes[c.super]
	end
	cache[key] = false
	return nil
end

function M.isA(class, parent)
	local c = M.classes[class]
	while c do
		if c.name == parent then
			return true
		end
		c = M.classes[c.super]
	end
	return parent == "Instance" and M.classes[class] == nil
end

return M
