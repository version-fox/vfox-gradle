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

local util = require("util")

--- The jar that lib/gradle-launcher.properties names
--- (jarFile=gradle-launcher-9.8.2.jar), or nil where the file or the entry is
--- missing. Releases before 9.4.0 have no such file.
local function jar_from_properties(path)
    local file = io.open(path .. "/lib/gradle-launcher.properties", "r")
    if file == nil then
        return nil
    end
    local jar
    for line in file:lines() do
        local value = line:match("^%s*jarFile%s*=%s*(.-)%s*$")
        if value ~= nil and value ~= "" then
            jar = value
        end
    end
    file:close()
    return jar
end

--- Records what identifies an installed Gradle: its launcher jar. That is the
--- jar lib/gradle-launcher.properties names, or lib/gradle-launcher-<version>.jar
--- where the file does not name one (releases before 9.4.0, from 0.9 on).
--- Facts are returned only while that jar can be opened, so a deleted jar or a
--- damaged install shows up as drift (unreadable), fixed by
--- `vfox install --reinstall`. An install whose jar cannot be found records
--- nothing, and vfox does not check it. One small file read, no processes, no
--- network. Forward slashes work on Windows too, so there is no separator handling.
function PLUGIN:Fingerprint(ctx)
    local path = ctx.path
    if type(path) ~= "string" or path == "" then
        return nil
    end
    local jar = jar_from_properties(path)
    if jar == nil and util:is_valid_version_name(ctx.version) then
        jar = "gradle-launcher-" .. ctx.version .. ".jar"
    end
    -- A jar name with a separator would open a file outside lib/.
    if jar == nil or jar:find("[/\\]") ~= nil then
        return nil
    end
    local file = io.open(path .. "/lib/" .. jar, "rb")
    if file == nil then
        return nil
    end
    file:close()
    return {
        facts = {
            launcher = jar,
        },
    }
end
