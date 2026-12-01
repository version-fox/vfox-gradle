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

local test = require("vfox.test")
local plugin = test.load({ os = "linux", arch = "amd64" })

-- vfox 1.0.13 and older do not know the Fingerprint hook: the core never loads
-- hooks/fingerprint.lua and the test proxy has no Fingerprint method. Load the
-- file directly and call PLUGIN instead, so the same assertions run on both.
local function call_fingerprint(path, version)
    if plugin.Fingerprint ~= nil then
        return plugin:Fingerprint({ path = path, version = version })
    end
    dofile(RUNTIME.pluginDirPath .. "/hooks/fingerprint.lua")
    return PLUGIN:Fingerprint({ path = path, version = version })
end

local cases = 0

-- The files of the faked machine, with their content. A jar only has to open,
-- so its content is empty. A jar that is not listed here was deleted.
local files = {
    -- 9.8.2: the properties file names the jar, and the jar is there.
    ["/fake/gradle-9.8.2/lib/gradle-launcher.properties"] = "dependencies=ant,groovy,guava\njarFile=gradle-launcher-9.8.2.jar\n",
    ["/fake/gradle-9.8.2/lib/gradle-launcher-9.8.2.jar"] = "",
    ["C:/fake/gradle-9.8.2/lib/gradle-launcher.properties"] = "jarFile=gradle-launcher-9.8.2.jar\r\n",
    ["C:/fake/gradle-9.8.2/lib/gradle-launcher-9.8.2.jar"] = "",
    -- 8.14.8: no properties file, so the jar is named by the version.
    ["/fake/gradle-8.14.8/lib/gradle-launcher-8.14.8.jar"] = "",
    -- 9.9.3: the properties file names a jar that was deleted.
    ["/fake/gradle-9.9.3/lib/gradle-launcher.properties"] = "jarFile=gradle-launcher-9.9.3.jar\n",
    -- A jar name with a separator would be opened outside lib/: it is refused.
    ["/fake/escape/lib/gradle-launcher.properties"] = "jarFile=../gradle-launcher-9.9.9.jar\n",
}

local function open_fake(content)
    local lines = {}
    for line in (content .. "\n"):gmatch("(.-)\n") do
        table.insert(lines, line)
    end
    return {
        lines = function()
            local i = 0
            return function()
                i = i + 1
                return lines[i]
            end
        end,
        close = function() end,
    }
end

local original_open = io.open
io.open = function(path, mode)
    if files[path] ~= nil then
        return open_fake(files[path])
    end
    return original_open(path, mode)
end

-- The jar that the properties file names is the fact, on Linux and Windows paths.
local found = call_fingerprint("/fake/gradle-9.8.2", "9.8.2")
assert(
    found ~= nil and found.facts ~= nil and found.facts.launcher == "gradle-launcher-9.8.2.jar",
    "launcher fact missing"
)
cases = cases + 1
found = call_fingerprint("C:/fake/gradle-9.8.2", "9.8.2")
assert(found ~= nil and found.facts.launcher == "gradle-launcher-9.8.2.jar", "windows path should read the same file")
cases = cases + 1

-- Releases before 9.4.0 have no properties file: their jar is named by the version.
found = call_fingerprint("/fake/gradle-8.14.8", "8.14.8")
assert(found ~= nil and found.facts.launcher == "gradle-launcher-8.14.8.jar", "8.14.8 should record its own jar")
cases = cases + 1

-- A jar that cannot be opened records nothing: vfox then reports the facts it
-- recorded at install time as unreadable, which is the drift to see.
assert(
    call_fingerprint("/fake/gradle-9.9.3", "9.9.3") == nil,
    "a deleted jar named by the properties should record nothing"
)
assert(call_fingerprint("/fake/gradle-8.14.6", "8.14.6") == nil, "a missing jar before 9.4.0 should record nothing")
cases = cases + 2

-- 0.8 has no launcher jar and no properties file: nothing to record, no error.
assert(call_fingerprint("/fake/gradle-0.8", "0.8") == nil, "0.8 has no launcher jar to record")
cases = cases + 1

-- A jar name that leaves lib/ is refused, not opened.
assert(call_fingerprint("/fake/escape", "9.9.9") == nil, "a jar name with a separator should record nothing")
cases = cases + 1

-- Without a path, or without a version to name the jar, there is nothing to read.
assert(call_fingerprint("", "9.8.2") == nil, "empty path should record no facts")
assert(call_fingerprint("/fake/gradle-8.14.8", nil) == nil, "no version and no properties should record no facts")
assert(call_fingerprint("/fake/gradle-8.14.8", "latest") == nil, "latest is not a version to name a jar")
cases = cases + 3

io.open = original_open

print("PASS: " .. cases .. " Fingerprint cases")
