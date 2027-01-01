-- Copyright 2026 Han Li and contributors
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--   http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.

-- Gradle's stop command acknowledges shutdown before the daemon process exits.
-- On Windows, even that short interval can keep the distribution's jars locked.
local function running_daemons(launcher)
    local pipe = io.popen("if exist " .. launcher .. " " .. launcher .. " --status")
    if not pipe then
        return {}
    end
    local ids = {}
    -- vfox 1.1.0 on Windows exposes read and close, but not lines.
    local output = pipe:read("*a") or ""
    pipe:close()
    for line in output:gmatch("[^\r\n]+") do
        local pid, status = line:match("^%s*(%d+)%s+(%u+)%s")
        if status == "IDLE" or status == "BUSY" or status == "CANCELED" then
            table.insert(ids, pid)
        end
    end
    return ids
end

--- Stop this Gradle version's daemons before vfox removes its open jars.
function PLUGIN:PreUninstall(ctx)
    local path = ctx.main.path
    if type(path) ~= "string" or path == "" then
        return
    end

    if RUNTIME.osType == "windows" then
        -- cmd expands % even inside quotes and can expand ! with delayed expansion.
        if path:find('[%%"%c!]') then
            return
        end
        local launcher = '"' .. path .. [[\bin\gradle.bat"]]
        local listed, ids = pcall(running_daemons, launcher)
        local ran, code = pcall(os.execute, "if exist " .. launcher .. " " .. launcher .. " --stop")
        if ran and code == 0 and listed and #ids > 0 then
            -- Only numeric PIDs reported live by this release in this user's
            -- registry, never every java process. Time out if one stays busy.
            -- cmd searches the current directory before PATH. Never let a
            -- project-local executable handle the daemon PIDs.
            local root = os.getenv("SystemRoot")
            if type(root) ~= "string" or not root:match("^%a:[/\\]") or root:find('[%%"%c!]') then
                return
            end
            local powershell = '"' .. root:gsub("[/\\]+$", "") .. [[\System32\WindowsPowerShell\v1.0\powershell.exe"]]
            pcall(
                os.execute,
                "if exist "
                    .. powershell
                    .. " "
                    .. powershell
                    .. ' -NoProfile -NonInteractive -Command "Get-Process -Id '
                    .. table.concat(ids, ",")
                    .. ' -ErrorAction SilentlyContinue | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue"'
            )
        end
    else
        local launcher = (path .. "/bin/gradle"):gsub("'", "'\\''")
        pcall(os.execute, "'" .. launcher .. "' --stop")
    end
    -- Failure (for example, no JDK) must not block an otherwise valid uninstall.
end
