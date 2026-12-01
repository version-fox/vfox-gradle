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
        SCOOP = "D:\\scoop",
        SCOOP_GLOBAL = "E:\\scoop-global",
        ChocolateyInstall = "D:\\choco",
        GRADLE_HOME = "D:\\Tools\\gradle-9.6.0",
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
    ["C:\\Users\\me\\AppData\\Local\\mise\\installs\\gradle"] = "8.14.6\r\n8\r\n",
    ["D:\\scoop\\apps\\gradle-bin"] = "9.9.3\r\ncurrent\r\n",
    ["E:\\scoop-global\\apps\\gradle7"] = "7.6.6\r\n",
    ["D:\\choco\\lib\\gradle\\tools"] = "gradle-9.9.1\r\n",
}

-- The links and junctions among the names of a listing: dir /ad-l leaves them out.
local links = {
    ["C:\\Users\\me\\AppData\\Local\\mise\\installs\\gradle"] = { ["8"] = true },
    ["D:\\scoop\\apps\\gradle-bin"] = { ["current"] = true },
}

local original_popen = io.popen
io.popen = function(command)
    table.insert(commands, command)
    local dir = command:match('"([^"]+)"')
    local output = dir and listings[dir] or ""
    if dir ~= nil and command:find("/ad-l ", 1, true) then
        local kept = {}
        for name in output:gmatch("[^\r\n]+") do
            if not (links[dir] and links[dir][name]) then
                table.insert(kept, name .. "\r\n")
            end
        end
        output = table.concat(kept)
    end
    return {
        read = function(_, _)
            return output
        end,
        close = function() end,
    }
end

-- The Gradle homes on the faked machine: their bin holds gradle.bat.
local homes = {
    ["C:\\Gradle\\odd&name\\bin\\gradle.bat"] = true,
    ["C:\\Users\\me\\AppData\\Local\\mise\\installs\\gradle\\8.14.6\\bin\\gradle.bat"] = true,
    ["C:\\Users\\me\\AppData\\Local\\mise\\installs\\gradle\\8\\bin\\gradle.bat"] = true,
    ["D:\\scoop\\apps\\gradle-bin\\9.9.3\\bin\\gradle.bat"] = true,
    ["D:\\scoop\\apps\\gradle-bin\\current\\bin\\gradle.bat"] = true,
    ["E:\\scoop-global\\apps\\gradle7\\7.6.6\\bin\\gradle.bat"] = true,
    ["D:\\choco\\lib\\gradle\\tools\\gradle-9.9.1\\bin\\gradle.bat"] = true,
    ["D:\\Tools\\gradle-9.6.0\\bin\\gradle.bat"] = true,
}
local original_open = io.open
io.open = function(path, mode)
    if homes[path] then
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
cases = cases + 1

-- mise's real directories come from dir /b /ad-l, which leaves its link 8 out.
assert(
    ran('dir /b /ad-l "C:\\Users\\me\\AppData\\Local\\mise\\installs\\gradle" 2>nul'),
    "mise is listed without its links: " .. table.concat(commands, " | ")
)
assert(got["8.14.6"] ~= nil and got["8.14.6"].note == "via mise", "mise 8.14.6 should be found")
assert(got["8"] == nil, "mise link 8 should be skipped")
cases = cases + 3

-- Scoop: the Main bucket's gradle-bin under SCOOP, a Versions app under
-- SCOOP_GLOBAL, and the current junction left out by its name.
assert(got["9.9.3"] ~= nil, "Scoop gradle-bin 9.9.3 should be found")
assert(got["9.9.3"].path == "D:\\scoop\\apps\\gradle-bin\\9.9.3", "Scoop path: " .. tostring(got["9.9.3"].path))
assert(got["7.6.6"] ~= nil, "global Scoop gradle7 should be found")
assert(
    got["7.6.6"].path == "E:\\scoop-global\\apps\\gradle7\\7.6.6",
    "global Scoop path: " .. tostring(got["7.6.6"].path)
)
assert(ran('dir /b /ad "E:\\scoop-global\\apps\\gradle7" 2>nul'), "the global Scoop app is listed")
cases = cases + 4

-- Chocolatey under ChocolateyInstall, and GRADLE_HOME as a home directly.
assert(got["9.9.1"] ~= nil, "Chocolatey under ChocolateyInstall should be found")
assert(
    got["9.9.1"].path == "D:\\choco\\lib\\gradle\\tools\\gradle-9.9.1",
    "Chocolatey path: " .. tostring(got["9.9.1"].path)
)
assert(got["9.6.0"] ~= nil and got["9.6.0"].path == "D:\\Tools\\gradle-9.6.0", "GRADLE_HOME should be found")
cases = cases + 3

-- Nothing else: the six installs above, each once.
assert(#found == 6, "expected 6 installs, got " .. #found)
cases = cases + 1

print("PASS: " .. cases .. " Windows Detect cases")
