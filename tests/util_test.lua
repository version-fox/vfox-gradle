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
test.load()
local util = require("util")

local cases = 0

-- compare_versions(a, b) is true when a comes before b in a list that starts with
-- the newest version, which is what table.sort wants from Available.
local function newer(a, b)
    return util:compare_versions({ version = a }, { version = b })
end

local function check(a, b, expected)
    assert(newer(a, b) == expected, ("%s before %s: expected %s"):format(a, b, tostring(expected)))
    cases = cases + 1
end

-- Numbers, not text: 8.14 is newer than 8.7, and 10.0 would be newer than 9.8.2.
check("8.14", "8.7", true)
check("8.7", "8.14", false)
check("10.0", "9.8.2", true)
check("9.8.2", "9.8.1", true)
check("9.0.0", "8.14.6", true)
check("8.14.6", "8.14.3", true)

-- A release with fewer numbers counts as if it ended in zeros: Gradle writes
-- 8.14 for 8.14.0 and 9.0.0 for the first release of 9. Neither is before the
-- other, as table.sort needs of two equal elements.
check("8.14", "8.14.1", false)
check("8.14.1", "8.14", true)
check("8.14", "8.14.0", false)
check("8.14.0", "8.14", false)
check("9.0", "9.0.0", false)
check("9.0.0", "9.0", false)
check("8.7", "8.7", false)

-- The headers of a download carry the User-Agent that vfox builds for the requests
-- of the plugin itself, worded as vfox's ComputeUserAgent words it:
-- "vfox/<vfox version> vfox-<plugin name>/<plugin version>", with "vfox" alone
-- where vfox gives no version and no "/<plugin version>" where there is none.
local function agent(runtime_version, plugin_name, plugin_version)
    local saved = { RUNTIME.version, PLUGIN.name, PLUGIN.version }
    RUNTIME.version, PLUGIN.name, PLUGIN.version = runtime_version, plugin_name, plugin_version
    local headers = util:download_headers()
    RUNTIME.version, PLUGIN.name, PLUGIN.version = saved[1], saved[2], saved[3]
    return headers["User-Agent"]
end

for _, case in ipairs({
    { { "1.0.13", "gradle", "0.1.1" }, "vfox/1.0.13 vfox-gradle/0.1.1" },
    { { "1.0.13", "gradle", nil }, "vfox/1.0.13 vfox-gradle" },
    { { "1.0.13", "gradle", "" }, "vfox/1.0.13 vfox-gradle" },
    { { "", "gradle", "0.1.1" }, "vfox vfox-gradle/0.1.1" },
    { { nil, "gradle", "0.1.1" }, "vfox vfox-gradle/0.1.1" },
    { { "1.0.13", nil, "0.1.1" }, "vfox/1.0.13 vfox-gradle/0.1.1" },
    { { "1.0.13", "vfox-gradle", "0.1.1" }, "vfox/1.0.13 vfox-gradle/0.1.1" },
}) do
    local args, expected = case[1], case[2]
    local got = agent(args[1], args[2], args[3])
    assert(got == expected, ("User-Agent: expected %s, got %s"):format(expected, got))
    cases = cases + 1
end

-- What the VM gives is what a real install sends, and it is never Go's default.
local real = util:download_headers()["User-Agent"]
assert(real == "vfox/" .. RUNTIME.version .. " vfox-gradle/" .. PLUGIN.version, "User-Agent: " .. real)
assert(not real:find("Go-http-client", 1, true) and not real:find("nil", 1, true), "User-Agent: " .. real)
cases = cases + 2

-- The download URL is the only other thing the module holds.
assert(util.DownloadInfoUrl:format("8.7") == "https://services.gradle.org/distributions/gradle-8.7-bin.zip")
assert(util.AvailableVersionsUrl == "https://services.gradle.org/versions/all")
cases = cases + 2

-- Scoop's config is JSON, which doubles the backslashes of a path. json_string
-- decodes the value of one key, without regard to the key's case, and only that.
assert(util:json_string('{"global_path": "D:\\\\scoop-global"}', "global_path") == "D:\\scoop-global")
assert(
    util:json_string('{\n    "global_path":"E:\\\\x\\\\y",\n    "root_path": "C:\\\\s"\n}', "global_path") == "E:\\x\\y"
)
assert(util:json_string('{"Global_Path": "F:\\\\g"}', "global_path") == "F:\\g", "keys are not case sensitive")
assert(util:json_string('{"global_path": "a\\"b"}', "global_path") == 'a"b', "an escaped quote stays in the value")
assert(util:json_string('{"note": "global_path"}', "global_path") == nil, "a value is not a key")
assert(util:json_string('{"global_path": 5}', "global_path") == nil, "a number is not a path")
assert(util:json_string('{"root_path": "C:\\\\s"}', "global_path") == nil, "a missing key gives nothing")
assert(util:json_string('{"global_path": "open', "global_path") == nil, "an unterminated value gives nothing")
assert(util:json_string("", "global_path") == nil)
cases = cases + 9

-- Scoop reads the config in its root when that exists, else in %XDG_CONFIG_HOME%\scoop
-- or ~\.config\scoop.
local paths = util:scoop_config_paths({ SCOOP = "D:\\scoop" }, "C:\\Users\\me")
assert(paths[1] == "D:\\scoop\\config.json" and paths[2] == "C:\\Users\\me\\.config\\scoop\\config.json")
paths = util:scoop_config_paths({}, "C:\\Users\\me")
assert(paths[1] == "C:\\Users\\me\\scoop\\config.json" and paths[2] == "C:\\Users\\me\\.config\\scoop\\config.json")
paths = util:scoop_config_paths({ XDG_CONFIG_HOME = "D:\\cfg" }, "C:\\Users\\me")
assert(paths[2] == "D:\\cfg\\scoop\\config.json")
cases = cases + 3

-- Global installs: SCOOP_GLOBAL wins, then the config's global_path, then
-- %ProgramData%\scoop.
local function has_root_at(roots, path)
    for _, root in ipairs(roots) do
        if root.path == path then
            return true
        end
    end
    return false
end
local env_wins = util:detect_roots(
    "windows",
    { USERPROFILE = "C:\\Users\\me", SCOOP_GLOBAL = "E:\\env-global" },
    { scoop_global_path = "F:\\from-config" }
)
assert(has_root_at(env_wins, "E:\\env-global\\apps\\gradle7"), "SCOOP_GLOBAL should win")
assert(not has_root_at(env_wins, "F:\\from-config\\apps\\gradle7"), "global_path is read only without SCOOP_GLOBAL")
local from_config = util:detect_roots(
    "windows",
    { USERPROFILE = "C:\\Users\\me" },
    { scoop_global_path = "F:\\from-config" }
)
assert(has_root_at(from_config, "F:\\from-config\\apps\\gradle7"), "global_path should be used")
assert(not has_root_at(from_config, "C:\\ProgramData\\scoop\\apps\\gradle7"), "ProgramData is the fallback")
local fallback = util:detect_roots("windows", { USERPROFILE = "C:\\Users\\me" }, {})
assert(has_root_at(fallback, "C:\\ProgramData\\scoop\\apps\\gradle7"), "ProgramData is the default")
cases = cases + 5

-- The user's apps: SCOOP wins, then the config's root_path, then ~\scoop.
local env_root = util:detect_roots(
    "windows",
    { USERPROFILE = "C:\\Users\\me", SCOOP = "D:\\env-scoop" },
    { scoop_root_path = "G:\\config-scoop" }
)
assert(has_root_at(env_root, "D:\\env-scoop\\apps\\gradle-bin"), "SCOOP should win")
assert(not has_root_at(env_root, "G:\\config-scoop\\apps\\gradle-bin"), "root_path is read only without SCOOP")
local config_root = util:detect_roots(
    "windows",
    { USERPROFILE = "C:\\Users\\me" },
    { scoop_root_path = "G:\\config-scoop" }
)
assert(has_root_at(config_root, "G:\\config-scoop\\apps\\gradle-bin"), "root_path should be used")
assert(not has_root_at(config_root, "C:\\Users\\me\\scoop\\apps\\gradle-bin"), "~\\scoop is only the fallback")
local user_default = util:detect_roots("windows", { USERPROFILE = "C:\\Users\\me" }, {})
assert(has_root_at(user_default, "C:\\Users\\me\\scoop\\apps\\gradle-bin"), "~\\scoop is the default")
cases = cases + 5

-- Windows PowerShell 5.1 writes &, ', < and > as \u0026, \u0027, \u003c and \u003e,
-- and the escapes stand for the characters themselves. A character outside ASCII
-- comes out of a \uXXXX escape as its UTF-8 bytes; a surrogate pair is one character.
assert(
    util:json_string('{"root_path": "C:\\u0026x\\u0027y\\u003c\\u003e"}', "root_path") == "C:&x'y<>",
    "\\u0026 and \\u0027"
)
assert(
    util:json_string('{"root_path": "\\u4e2d\\u6587"}', "root_path") == "\228\184\173\230\150\135",
    "a BMP character"
)
assert(util:json_string('{"root_path": "\\ud83d\\ude00"}', "root_path") == "\240\159\152\128", "a surrogate pair")
assert(util:json_string('{"root_path": "\\ud83d"}', "root_path") == nil, "a lone surrogate is refused")
assert(util:json_string('{"root_path": "a\\/b\\tc"}', "root_path") == "a/b\tc", "an escaped slash and a tab")
assert(util:json_string('{"root_path": "a\\qb"}', "root_path") == nil, "an unknown escape is refused")
assert(
    util:json_string('{"root_path": "C:\\\\u0026"}', "root_path") == "C:\\u0026",
    "an escaped backslash is not a \\u escape"
)
cases = cases + 7

print("PASS: " .. cases .. " version comparison cases")
