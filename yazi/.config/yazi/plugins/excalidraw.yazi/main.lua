local M = {}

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
end

function M:seek() end

function M:preload(job)
	local cache = ya.file_cache(job)
	if not cache or fs.cha(cache) then
		return true
	end

	local full = tostring(cache) .. ".full"
	local status, err = Command("excalidraw-export"):arg({ tostring(job.file.path), "-o", full, "--scale", "1" }):status()
	if not status then
		return true, Err("Failed to start `excalidraw-export`, error: %s", err)
	elseif not status.success then
		return false, Err("`excalidraw-export` exited with error code: %s", status.code)
	end

	-- a large drawing exports to more pixels than Yazi loads
	local size = string.format("%dx%d>", rt.preview.max_width, rt.preview.max_height)
	status, err = Command("magick"):arg({ "PNG:" .. full, "-thumbnail", size, "WEBP:" .. tostring(cache) }):status()
	fs.remove("file", Url(full))
	if not status then
		return true, Err("Failed to start `magick`, error: %s", err)
	elseif not status.success then
		return false, Err("`magick` exited with error code: %s", status.code)
	else
		return true
	end
end

return M
