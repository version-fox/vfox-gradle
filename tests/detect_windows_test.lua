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

local plugin = require("vfox.test").load({
    os = "windows",
    arch = "amd64",
    env = {
        USERPROFILE = "C:\\Users\\me",
    },
})

-- vfox 1.0.13 and older do not know the Detect hook: the core never loads
-- hooks/detect.lua there. Load the file directly and call PLUGIN instead.
local function call_detect()
    if plugin.Detect ~= nil then
        return plugin:Detect({})
    end
    dofile(RUNTIME.pluginDirPath .. "/hooks/detect.lua")
    return PLUGIN:Detect({})
end

local cases = 0

-- Every command the plugin hands to io.popen, in order.
local commands = {}

-- What `dir` prints for each directory, keyed by the path in the command's
-- double quotes. The directory holding "100%" lists it too: the plugin must
-- not ask cmd about it.
local listings = {
    ["C:\\Gradle"] = "odd&name\r\n100%\r\n",
    ["C:\\Gradle\\odd&name\\lib"] = "gradle-launcher-8.14.7.jar\r\n",
}

local original_popen = io.popen
io.popen = function(command)
    table.insert(commands, command)
    local dir = command:match('"([^"]+)"')
    local output = dir and listings[dir] or ""
    return {
        read = function(_, _)
            return output
        end,
        close = function() end,
    }
end

-- The one Gradle home: its bin holds gradle.bat.
local original_open = io.open
io.open = function(path, mode)
    if path == "C:\\Gradle\\odd&name\\bin\\gradle.bat" then
        return { close = function() end }
    end
    return original_open(path, mode)
end

local found = call_detect()
io.popen = original_popen
io.open = original_open

local got = {}
for _, entry in ipairs(found) do
    got[entry.version] = entry
end

local function ran(command)
    for _, issued in ipairs(commands) do
        if issued == command then
            return true
        end
    end
    return false
end

-- The directory name carries no version, so the launcher jar in lib/ names it.
-- The listing of lib/ is `dir /b`: /ad would print only directories and never
-- show the jar.
assert(got["8.14.7"] ~= nil, "odd&name should be found through its launcher jar")
assert(got["8.14.7"].path == "C:\\Gradle\\odd&name", "path: " .. tostring(got["8.14.7"].path))
assert(ran('dir /b /ad "C:\\Gradle" 2>nul'), "C:\\Gradle is listed: " .. table.concat(commands, " | "))
assert(ran('dir /b "C:\\Gradle\\odd&name\\lib" 2>nul'), "lib is listed with dir /b: " .. table.concat(commands, " | "))
cases = cases + 4

-- Every command quotes the path, so cmd reads a & inside it as text.
for _, command in ipairs(commands) do
    assert(command:match('^dir /b[%w /%-]* ".+" 2>nul$') ~= nil, "unquoted command: " .. command)
    cases = cases + 1
end

-- cmd expands %NAME% even inside double quotes: a path with % is never run.
for _, command in ipairs(commands) do
    assert(not command:find("100%", 1, true), "a path with % reached cmd: " .. command)
end
assert(#found == 1, "only odd&name should be found, got " .. #found)
cases = cases + 2

print("PASS: " .. cases .. " Windows Detect cases")
