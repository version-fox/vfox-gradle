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

require("vfox.test").load({ os = "linux", arch = "amd64" })

if PLUGIN == nil or PLUGIN.shadowHints == nil then
    dofile(RUNTIME.pluginDirPath .. "/metadata.lua")
end

local cases = 0

-- vfox prints each hint whose match occurs in the shadowing path, ignoring case.
local function matching(path)
    local lower = path:lower()
    local names = {}
    for _, hint in ipairs(PLUGIN.shadowHints) do
        if lower:find(hint.match:lower(), 1, true) ~= nil then
            table.insert(names, hint.match)
        end
    end
    return names
end

-- Each path a manager puts a Gradle in gets one hint, and only that one: vfox
-- prints every hint that matches.
local expected = {
    { "/home/me/.sdkman/candidates/gradle/8.7/bin/gradle", "sdkman" },
    { "/home/me/.local/share/mise/shims/gradle", "/mise/shims" },
    { "/home/me/.local/share/mise/installs/gradle/8.14.8/bin/gradle", "/mise/installs" },
    { "C:\\Users\\me\\AppData\\Local\\mise\\shims\\gradle.bat", "\\mise\\shims" },
    { "C:\\Users\\me\\AppData\\Local\\mise\\installs\\gradle\\8.14.8\\bin\\gradle.bat", "\\mise\\installs" },
    { "/home/me/.asdf/shims/gradle", "asdf" },
    { "/opt/homebrew/Cellar/gradle/9.8.0/libexec/bin/gradle", "homebrew" },
    { "/opt/homebrew/bin/gradle", "homebrew" },
    { "/home/linuxbrew/.linuxbrew/bin/gradle", "linuxbrew" },
    { "C:\\ProgramData\\chocolatey\\bin\\gradle.exe", "chocolatey" },
    { "C:\\Users\\me\\scoop\\shims\\gradle.ps1", "scoop" },
    { "C:\\Users\\me\\AppData\\Local\\Microsoft\\WinGet\\Links\\gradle.exe", "winget" },
}
for _, case in ipairs(expected) do
    local names = matching(case[1])
    assert(
        #names == 1 and names[1] == case[2],
        case[1] .. " should have one hint, " .. case[2] .. ", got: " .. table.concat(names, ", ")
    )
    cases = cases + 1
end

-- ~/premise is not mise, and a folder named gradle is no manager.
assert(#matching("/home/me/premise/tools/bin/gradle") == 0, "premise is not mise")
assert(#matching("/home/me/tools/gradle/bin/gradle") == 0, "a gradle folder is not a manager")
cases = cases + 2

-- The hints name commands that do what they say: the ones that take a version
-- say so, and none names a command that fails.
for _, hint in ipairs(PLUGIN.shadowHints) do
    assert(hint.match ~= "gradle", "the catch-all hint should be gone")
    assert(not hint.message:find("`winget uninstall", 1, true), "winget has no Gradle package: " .. hint.message)
    assert(not hint.message:find("path.mode baseline", 1, true), "baseline is the default: " .. hint.message)
    for _, bare in ipairs({ "`sdk uninstall gradle`", "`mise uninstall gradle`", "`asdf uninstall gradle`" }) do
        assert(not hint.message:find(bare, 1, true), bare .. " needs a version: " .. hint.message)
    end
    cases = cases + 1
end

print("PASS: " .. cases .. " shadow hint cases")
