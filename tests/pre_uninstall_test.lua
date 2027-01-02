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

local plugin = require("vfox.test").load({ os = "linux", arch = "amd64" })

local function commands_for(system, path, status_text, stop_result, system_root)
    RUNTIME.osType = system
    local original_popen, original_execute, original_getenv = io.popen, os.execute, os.getenv
    os.getenv = function(name)
        if name == "SystemRoot" then
            if system_root == false then
                return nil
            end
            return system_root or [[C:\Windows]]
        end
        return original_getenv(name)
    end
    local commands = {}
    io.popen = function(command)
        table.insert(commands, command)
        if status_text == nil then
            return nil
        end
        return {
            read = function(_, format)
                assert(format == "*a")
                return status_text
            end,
            close = function() end,
        }
    end
    os.execute = function(command)
        table.insert(commands, command)
        if stop_result == "error" then
            error("could not launch Gradle")
        end
        return stop_result or 0
    end
    local ok, err = pcall(function()
        plugin:PreUninstall({ main = { path = path, version = "8.10" } })
    end)
    io.popen, os.execute, os.getenv = original_popen, original_execute, original_getenv
    assert(ok, tostring(err))
    return commands
end

local win = [[C:\Gradle Tools\a&b\gradle-8.10]]
local bat = '"' .. win .. [[\bin\gradle.bat"]]
local prefix = "if exist " .. bat .. " " .. bat
local cmds = commands_for("windows", win, "  42 IDLE 8.10\r\n333 STOPPED prior\r\n\r\n77 BUSY 8.10\r\n98 CANCELED 8.10")
assert(#cmds == 3 and cmds[1] == prefix .. " --status" and cmds[2] == prefix .. " --stop")
local powershell = [["C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"]]
assert(cmds[3]:find("if exist " .. powershell .. " " .. powershell .. " -NoProfile ", 1, true) == 1)
assert(cmds[3]:find("Get-Process -Id 42,77,98 ", 1, true) and cmds[3]:find("Wait-Process -Timeout ", 1, true))
local other = commands_for("windows", win, "42 IDLE 8.10", 0, [[D:\Windows System]])
assert(other[3]:find([["D:\Windows System\System32\WindowsPowerShell\v1.0\powershell.exe"]], 1, true))
assert(#commands_for("windows", win, "42 IDLE 8.10", 0, false) == 2)
assert(#commands_for("windows", win, "42 IDLE 8.10", 0, [[relative\Windows]]) == 2)
assert(#commands_for("windows", win, "42 IDLE 8.10", 0, [[C:\%untrusted%]]) == 2)
assert(#commands_for("windows", win, "42 IDLE 8.10", 0, [[C:\!untrusted!]]) == 2)
assert(
    commands_for("windows", win, "42 IDLE 8.10", 0, [[C:\Windows\]])[3]
        == commands_for("windows", win, "42 IDLE 8.10")[3]
)
assert(#commands_for("windows", win, "no running daemons") == 2)
assert(#commands_for("windows", win, nil, 1) == 2)
assert(#commands_for("windows", win, "42 IDLE 8.10", "error") == 2)
assert(#commands_for("windows", [[C:\100%\gradle]]) == 0)
assert(#commands_for("windows", "") == 0)
local posix = "/opt/Gradle Tools/it's 8.10"
local command = [['/opt/Gradle Tools/it'\''s 8.10/bin/gradle' --stop]]
assert(commands_for("linux", posix)[1] == command)
assert(commands_for("darwin", posix, nil, "error")[1] == command)
print("PASS: PreUninstall stops the selected Gradle and waits for its Windows daemon")
