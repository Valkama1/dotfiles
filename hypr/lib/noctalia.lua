---@module 'hl'
-- Every call into Noctalia goes through here, so the CLI form is one line to
-- change if it moves again (v4 used `qs -c noctalia-shell ipc call ...`).
-- Command vocabulary: https://noctalia.dev/noctalia/ipc/

local M = {}

M.bin = "noctalia"

--- Full shell command for a Noctalia IPC call.
---@param command string e.g. "panel-toggle launcher"
---@return string
function M.msg(command)
    return M.bin .. " msg " .. command
end

--- exec_cmd dispatcher for a Noctalia IPC call.
---@param command string
function M.dispatch(command)
    return hl.dsp.exec_cmd(M.msg(command))
end

return M
