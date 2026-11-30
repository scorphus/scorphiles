--- @sync entry

local state = os.getenv("HOME") .. "/.local/state/yazi/sort"

local function sort(by, reverse)
	ya.emit("sort", { by, reverse = reverse })
end

local M = {}

function M:setup()
	local file = io.open(state)
	if not file then
		return
	end
	local by, reverse = file:read("l", "l")
	file:close()
	if by then
		sort(by, reverse == "reverse")
	end
end

function M:entry(job)
	local by, reverse = job.args[1], job.args.reverse == true
	sort(by, reverse)

	local file = io.open(state, "w")
	if file then
		file:write(by, "\n", reverse and "reverse" or "", "\n")
		file:close()
	end
end

return M
