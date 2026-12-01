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

-- The files of the faked machine, with their content. An empty content stands for
-- a file that only has to open, such as the gradle.bat of a Gradle home.
local files = {}

-- What `dir` prints for each directory, keyed by the path in the command's quotes.
local listings = {}

-- Every command the plugin hands to io.popen.
local commands = {}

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

local original_open = io.open
io.open = function(path, mode)
    local content = files[path]
    if content ~= nil then
        return {
            read = function(_, _)
                return content
            end,
            close = function() end,
        }
    end
    return original_open(path, mode)
end

local function mentions(text)
    for _, command in ipairs(commands) do
        if command:find(text, 1, true) then
            return true
        end
    end
    return false
end

local function by_version(list)
    local map = {}
    for _, entry in ipairs(list) do
        map[entry.version] = entry
    end
    return map
end

-- Scoop's config in the user's profile names the user's root and the global root.
-- The backslashes of the paths are doubled, as ConvertTo-Json writes them.
files["C:\\Users\\me\\.config\\scoop\\config.json"] =
    '{\n    "global_path": "F:\\\\scoop-config-global",\n    "root_path": "G:\\\\scoop-user"\n}\n'
files["F:\\scoop-config-global\\apps\\gradle7\\7.6.6\\bin\\gradle.bat"] = ""
listings["F:\\scoop-config-global\\apps\\gradle7"] = "7.6.6\r\n"
files["G:\\scoop-user\\apps\\gradle-bin\\9.9.3\\bin\\gradle.bat"] = ""
listings["G:\\scoop-user\\apps\\gradle-bin"] = "9.9.3\r\n"

local got = by_version(call_detect())
assert(got["7.6.6"] ~= nil, "a global install in global_path should be found")
assert(got["7.6.6"].path == "F:\\scoop-config-global\\apps\\gradle7\\7.6.6", "path: " .. tostring(got["7.6.6"].path))
assert(
    mentions('dir /b /ad "F:\\scoop-config-global\\apps\\gradle7" 2>nul'),
    "the global root is listed: " .. table.concat(commands, " | ")
)
assert(not mentions("ProgramData\\scoop"), "%ProgramData%\\scoop is only the fallback")
cases = cases + 4

-- root_path names the user's root, in place of ~\scoop.
assert(got["9.9.3"] ~= nil, "root_path should locate the user's apps")
assert(got["9.9.3"].path == "G:\\scoop-user\\apps\\gradle-bin\\9.9.3", "user path: " .. tostring(got["9.9.3"].path))
assert(
    mentions('dir /b /ad "G:\\scoop-user\\apps\\gradle-bin" 2>nul'),
    "the user root is listed: " .. table.concat(commands, " | ")
)
assert(not mentions("C:\\Users\\me\\scoop\\apps"), "~\\scoop is only the fallback")
cases = cases + 4

-- A line break or a quote in a root from the config would reach cmd inside the
-- command line. A file name holds neither, so such a root is refused: no command
-- mentions it, and none holds a line break.
files["C:\\Users\\me\\.config\\scoop\\config.json"] = '{"root_path": "G:\\\\a\\nb", "global_path": "H:\\\\x\\"y"}'
commands = {}
call_detect()
for _, command in ipairs(commands) do
    assert(not command:find("\n", 1, true), "a line break reached cmd: " .. command)
end
assert(not mentions("G:"), "a root with a line break was listed: " .. table.concat(commands, " | "))
assert(not mentions("H:"), "a root with a quote was listed: " .. table.concat(commands, " | "))
cases = cases + 3

-- A portable install keeps its config in its root, and Scoop reads that file alone:
-- the user's config, which names other roots, is not looked at.
files["C:\\Users\\me\\scoop\\config.json"] = '{"global_path": "H:\\\\portable-global"}'
files["H:\\portable-global\\apps\\gradle7\\7.4.2\\bin\\gradle.bat"] = ""
listings["H:\\portable-global\\apps\\gradle7"] = "7.4.2\r\n"
commands = {}
got = by_version(call_detect())
assert(got["7.4.2"] ~= nil, "the portable config's global_path should be used")
assert(
    got["7.4.2"].path == "H:\\portable-global\\apps\\gradle7\\7.4.2",
    "portable path: " .. tostring(got["7.4.2"].path)
)
assert(got["7.6.6"] == nil, "the user's config is not read when the portable one exists")
assert(not mentions("F:\\scoop-config-global"), "the user's config is not read when the portable one exists")
assert(not mentions("G:\\scoop-user"), "the user's root_path is not read when the portable config exists")
cases = cases + 5

io.popen = original_popen
io.open = original_open

print("PASS: " .. cases .. " Scoop config cases")
