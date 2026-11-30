local M = {}

local render = (os.getenv("YAZI_CONFIG_HOME") or os.getenv("HOME") .. "/.config/yazi") .. "/plugins/gpx.yazi/render.py"

function M:peek(job)
	local start, cache = os.clock(), ya.file_cache(job)
	if not cache then
		return
	end

	local ok, err = self:preload(job)
	if not ok or err then
		return ya.preview_widget(job, err)
	end

	ya.sleep(math.max(0, rt.preview.image_delay / 1000 + start - os.clock()))

	local _, err = ya.image_show(cache, job.area)
	ya.preview_widget(job, err)

	local nomap = Url(tostring(cache) .. ".nomap")
	if fs.cha(nomap) then
		fs.remove("file", nomap)
		fs.remove("file", cache)
	end
end

function M:seek() end

function M:preload(job)
	local cache = ya.file_cache(job)
	if not cache or fs.cha(cache) then
		return true
	end

	local width = rt.preview.max_width
	local output, err = Command("python3")
		:arg({ render, tostring(job.file.path), tostring(cache), tostring(width), tostring(math.min(rt.preview.max_height, width)) })
		:stderr(Command.PIPED)
		:output()
	if not output then
		return true, Err("Failed to start `python3`, error: %s", err)
	elseif not output.status.success then
		return false, Err("`render.py` failed: %s", output.stderr)
	else
		return true
	end
end

return M
