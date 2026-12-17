local M = {}

function M:setup()
	self.history = {}
	ps.sub("trash", function(event)
		table.insert(self.history, event.urls)
	end)
end

local pop = ya.sync(function(state)
	return table.remove(state.history)
end)

-- A stale entry on any mounted drive can break fs.trash.list() for all drives.
-- Look up only the original paths reported by this Yazi instance.
local function lookup(urls)
	local data = os.getenv("XDG_DATA_HOME") or os.getenv("HOME") .. "/.local/share"
	local dirs = { [data .. "/Trash/info"] = true }
	local wanted, names, latest = {}, {}, {}
	local partitions = fs.partitions()
	for _, url in ipairs(urls) do
		wanted[tostring(url)] = true
		names[tostring(url.name)] = true
		for _, part in ipairs(partitions) do
			if part.dist and url:starts_with(Url(part.dist)) then
				dirs[part.dist .. "/.Trash-" .. ya.uid() .. "/info"] = true
				dirs[part.dist .. "/.Trash/" .. ya.uid() .. "/info"] = true
			end
		end
	end

	for dir in pairs(dirs) do
		for _, file in ipairs(fs.read_dir(Url(dir), {}) or {}) do
			local name = tostring(file.url.name):match("^(.*)%.trashinfo$")
			if not name or not (names[name] or names[name:match("^(.*)%.%d+$")]) then
				goto continue
			end
			local ent = fs.trash.entry({ top = tostring(file.url), rel = Path.os("") })
			local path = ent and tostring(ent.original)
			local info = wanted[path] and fs.cha(file.url, false)
			if info and (not latest[path] or info.mtime > latest[path].time) then
				latest[path] = { entry = ent, time = info.mtime }
			end
			::continue::
		end
	end
	return latest
end

function M:entry()
	local urls = pop()
	if not urls then
		return ya.notify({ title = "Undo", content = "Nothing to restore", timeout = 2 })
	end

	local latest = lookup(urls)
	for _, url in ipairs(urls) do
		local item = latest[tostring(url)]
		local ok, err
		if item then
			ok, err = fs.trash.restore({ item.entry })
		end
		if not ok then
			local message = err and tostring(err) or "No trash entry for " .. tostring(url)
			ya.notify({ title = "Undo", content = message, level = "error", timeout = 5 })
		end
	end
	ya.emit("refresh", {})
end

return M
