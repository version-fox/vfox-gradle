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

local Util = {}

Util.__index = Util

local UtilSingleton = setmetatable({}, Util)
UtilSingleton.AvailableVersionsUrl = "https://services.gradle.org/versions/all"
UtilSingleton.DownloadInfoUrl = "https://services.gradle.org/distributions/gradle-%s-bin.zip"

function Util:compare_versions(v1o, v2o)
    local v1 = v1o.version
    local v2 = v2o.version
    local v1_parts = {}
    for part in string.gmatch(v1, "[^.]+") do
        table.insert(v1_parts, tonumber(part))
    end

    local v2_parts = {}
    for part in string.gmatch(v2, "[^.]+") do
        table.insert(v2_parts, tonumber(part))
    end

    for i = 1, math.max(#v1_parts, #v2_parts) do
        local v1_part = v1_parts[i] or 0
        local v2_part = v2_parts[i] or 0
        if v1_part > v2_part then
            return true
        elseif v1_part < v2_part then
            return false
        end
    end

    return false
end

--- Headers that vfox sends with the download of the archive. Without them vfox
--- identifies itself with the User-Agent of Go's HTTP client, `Go-http-client/1.1`,
--- and some mirrors (Huawei Cloud's) answer that with an error page in place of the
--- archive: vfox saves the answer and the install ends in `Checksum error`. The
--- requests of the plugin itself carry the User-Agent that vfox builds for it,
--- `vfox/<vfox version> vfox-gradle/<plugin version>`, so the download sends the
--- same, worded as vfox's `ComputeUserAgent` words it: `vfox` alone and no version
--- where vfox gives none.
--- @return table<string, string>
function Util:download_headers()
    local function present(value)
        return value ~= nil and value ~= ""
    end
    local name = "vfox-gradle"
    if PLUGIN ~= nil and present(PLUGIN.name) then
        name = PLUGIN.name:sub(1, 5) == "vfox-" and PLUGIN.name or "vfox-" .. PLUGIN.name
    end
    if PLUGIN ~= nil and present(PLUGIN.version) then
        name = name .. "/" .. PLUGIN.version
    end
    local runtime = "vfox"
    if RUNTIME ~= nil and present(RUNTIME.version) then
        runtime = runtime .. "/" .. RUNTIME.version
    end
    return { ["User-Agent"] = runtime .. " " .. name }
end

--- Whether a version name can be linked (`vfox link --detect` names what it finds).
--- vfox allows letters, digits, '.', '_', '+' and '-', starting with a letter or
--- digit, and not "latest".
--- @param version string
--- @return boolean
function Util:is_valid_version_name(version)
    if type(version) ~= "string" or version == "" or version == "latest" then
        return false
    end
    return version:match("^[A-Za-z0-9][A-Za-z0-9._+%-]*$") ~= nil
end

--- Version from a directory basename: "8.7" itself, "gradle-8.7", or
--- "gradle-9.5.1-bin" / "gradle-8.7-all" (the "-bin" / "-all" of a wrapper dist).
--- Returns nil where the name holds no version.
--- @param basename string
--- @return string|nil
function Util:parse_version_from_dirname(basename)
    if type(basename) ~= "string" or basename == "" then
        return nil
    end
    local version = basename:match("^gradle%-(.+)$") or basename
    -- A wrapper dist appends the distribution to the version: gradle-9.5.1-bin.
    version = version:gsub("%-bin$", ""):gsub("%-all$", "")
    if version == "" or version == "latest" or version == "current" then
        return nil
    end
    -- A bare word like "bin" or "tools" is not a version; Gradle releases start
    -- with a digit ("8.7", "9.8.2", "8.7-rc-1").
    if not version:match("^%d") then
        return nil
    end
    if not self:is_valid_version_name(version) then
        return nil
    end
    return version
end

--- Version from "gradle-launcher-9.8.2.jar" in the lib directory of an install.
--- @param filename string
--- @return string|nil
function Util:parse_version_from_launcher(filename)
    if type(filename) ~= "string" then
        return nil
    end
    local version = filename:match("^gradle%-launcher%-(.+)%.jar$")
    if version == nil or not self:is_valid_version_name(version) then
        return nil
    end
    return version
end

local function join_path(osType, a, b)
    if a == nil or a == "" or b == nil or b == "" then
        return nil
    end
    local sep = osType == "windows" and "\\" or "/"
    return (a:gsub("[/\\]+$", "")) .. sep .. b
end

--- Adds a scan root once for each kind and path. `options` may set `nested`,
--- `skip_links` and `subdir`, as Util:detect_roots describes.
local function add_root(roots, seen, path, kind, note, options)
    if path == nil or path == "" then
        return
    end
    local key = kind .. " " .. path
    if seen[key] then
        return
    end
    seen[key] = true
    options = options or {}
    table.insert(roots, {
        path = path,
        kind = kind,
        note = note,
        nested = options.nested or false,
        skip_links = options.skip_links or false,
        subdir = options.subdir,
    })
end

--- Where mise keeps its data: MISE_DATA_DIR, else XDG_DATA_HOME/mise,
--- else ~/.local/share/mise. MISE_INSTALLS_DIR moves installs/ on its own.
local function mise_data_dir(osType, env, home)
    if env.MISE_DATA_DIR ~= nil and env.MISE_DATA_DIR ~= "" then
        return env.MISE_DATA_DIR
    end
    if not (osType == "windows") then
        local xdg = env.XDG_DATA_HOME
        if xdg ~= nil and xdg ~= "" then
            return join_path(osType, xdg, "mise")
        end
    end
    if home == nil or home == "" then
        return nil
    end
    if osType == "windows" then
        local local_app_data = env.LOCALAPPDATA
        if (local_app_data == nil or local_app_data == "") and home ~= nil and home ~= "" then
            local_app_data = join_path(osType, home, "AppData\\Local")
        end
        if local_app_data ~= nil and local_app_data ~= "" then
            return join_path(osType, local_app_data, "mise")
        end
        return nil
    end
    return join_path(osType, home, ".local/share/mise")
end

--- Where asdf keeps its data: ASDF_DATA_DIR (older ASDF_DIR), else ~/.asdf.
local function asdf_data_dir(osType, env, home)
    local dir = env.ASDF_DATA_DIR
    if dir == nil or dir == "" then
        dir = env.ASDF_DIR
    end
    if (dir == nil or dir == "") and home ~= nil and home ~= "" then
        dir = join_path(osType, home, ".asdf")
    end
    if dir == nil or dir == "" then
        return nil
    end
    return dir
end

-- The escapes of JSON that stand for one character; \uXXXX is handled apart.
local JSON_ESCAPES = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
local HEX_DIGITS = "0123456789abcdef"

--- The UTF-8 bytes of a code point below 0x110000 that is not a surrogate.
--- @param code integer
--- @return string
local function utf8_bytes(code)
    if code < 0x80 then
        return string.char(code)
    elseif code < 0x800 then
        return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
    elseif code < 0x10000 then
        return string.char(0xE0 + math.floor(code / 0x1000), 0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
    end
    return string.char(
        0xF0 + math.floor(code / 0x40000),
        0x80 + math.floor(code / 0x1000) % 0x40,
        0x80 + math.floor(code / 0x40) % 0x40,
        0x80 + code % 0x40
    )
end

--- The four hex digits at `pos` of `text` as a number, or nil where they are not.
--- @param text string
--- @param pos integer
--- @return integer|nil
local function hex4(text, pos)
    local digits = text:sub(pos, pos + 3):lower()
    if #digits ~= 4 or digits:find("[^0123456789abcdef]") ~= nil then
        return nil
    end
    local value = 0
    for i = 1, 4 do
        value = value * 16 + (HEX_DIGITS:find(digits:sub(i, i), 1, true) - 1)
    end
    return value
end

--- The string value of `key` in a JSON object, or nil. Scoop writes its config
--- with ConvertTo-Json, which doubles the backslashes of a path, and Windows
--- PowerShell 5.1 writes some characters as \uXXXX (& for &). Each escape
--- decodes to the character it stands for, and a surrogate pair to one character.
--- The key is matched without regard to case, as PowerShell matches it. A
--- malformed value gives nil.
--- @param text string
--- @param key string
--- @return string|nil
function Util:json_string(text, key)
    if type(text) ~= "string" or type(key) ~= "string" or key == "" then
        return nil
    end
    local pattern = '"' .. key:lower():gsub("%p", "%%%0") .. '"%s*:%s*"'
    local _, quote_end = text:lower():find(pattern)
    if quote_end == nil then
        return nil
    end
    local value = {}
    local i = quote_end + 1
    while i <= #text do
        local char = text:sub(i, i)
        if char == '"' then
            return table.concat(value)
        end
        if char ~= "\\" then
            table.insert(value, char)
            i = i + 1
        elseif text:sub(i + 1, i + 1) == "u" then
            local code = hex4(text, i + 2)
            if code == nil then
                return nil
            end
            i = i + 6
            if code >= 0xD800 and code <= 0xDBFF then
                -- The high half of a surrogate pair; its low half is the next \uXXXX.
                local low = text:sub(i, i + 1) == "\\u" and hex4(text, i + 2) or nil
                if low == nil or low < 0xDC00 or low > 0xDFFF then
                    return nil
                end
                code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
                i = i + 6
            elseif code >= 0xDC00 and code <= 0xDFFF then
                return nil
            end
            table.insert(value, utf8_bytes(code))
        elseif JSON_ESCAPES[text:sub(i + 1, i + 1)] ~= nil then
            table.insert(value, JSON_ESCAPES[text:sub(i + 1, i + 1)])
            i = i + 2
        else
            return nil
        end
    end
    return nil
end

--- The files Scoop reads its config from, in the order it looks at them; it uses
--- the first that exists. That is config.json in its root (a portable install
--- keeps it there), then config.json in %XDG_CONFIG_HOME%\scoop, or in
--- ~\.config\scoop. The root is SCOOP, or ~\scoop.
--- @param env table<string, string|nil>
--- @param home string|nil the user's profile folder
--- @return string[]
function Util:scoop_config_paths(env, home)
    local root = env.SCOOP
    if root == nil or root == "" then
        root = join_path("windows", home, "scoop")
    end
    local config_home = env.XDG_CONFIG_HOME
    if config_home == nil or config_home == "" then
        config_home = join_path("windows", home, ".config")
    end
    local paths = {}
    if root ~= nil then
        table.insert(paths, join_path("windows", root, "config.json"))
    end
    if config_home ~= nil then
        table.insert(paths, join_path("windows", config_home, "scoop\\config.json"))
    end
    return paths
end

-- The Scoop apps that hold a Gradle: gradle-bin in the Main bucket, and gradle4
-- to gradle7 in Versions. `gradle` is the app earlier versions of the plugin read.
local SCOOP_APPS = { "gradle", "gradle-bin", "gradle4", "gradle5", "gradle6", "gradle7" }

-- mise keeps the versions in installs/gradle, with links named 8, 8.14 and
-- latest next to them: only the real directories are versions.
local MISE_ROOT = { nested = true, skip_links = true }

-- A Homebrew keg holds a bin/gradle wrapper; the Gradle home is the libexec
-- next to it, which has the lib that the launcher jar is read from.
local HOMEBREW_ROOT = { subdir = "libexec" }

--- Roots to scan for existing Gradle installations, for `vfox link --detect`.
--- `env` maps variable names to values (nil where unset), so tests can pass a
--- table instead of the real environment. `settings` holds the values the plugin
--- reads from files: `scoop_root_path` (the `root_path` in Scoop's config) and
--- `scoop_global_path` (its `global_path`).
--- Each root is `{ path, kind, note, nested, skip_links, subdir }`. The kind is
--- "container" (each immediate child may be a Gradle home), "home" (the path
--- itself may be one), or "wrapper" (a `wrapper/dists` directory whose
--- grandchildren may be). The options of a container:
---   nested      also checks one level deeper, for managers whose version
---               directory holds the home in a subdirectory instead of being
---               the home itself
---   skip_links  lists real directories only (MISE_ROOT)
---   subdir      the home is this subdirectory of each child (HOMEBREW_ROOT)
--- @param osType string "linux", "darwin" or "windows"
--- @param env table<string, string|nil>
--- @return table
function Util:detect_roots(osType, env, settings)
    env = env or {}
    settings = settings or {}
    local roots = {}
    local seen = {}
    local windows = osType == "windows"
    local home = windows and (env.USERPROFILE or env.HOME) or (env.HOME or env.USERPROFILE)

    if windows then
        local program_files = {}
        if env.ProgramFiles ~= nil and env.ProgramFiles ~= "" then
            table.insert(program_files, env.ProgramFiles)
        end
        if env["ProgramW6432"] ~= nil and env["ProgramW6432"] ~= "" then
            table.insert(program_files, env["ProgramW6432"])
        end
        if env["ProgramFiles(x86)"] ~= nil and env["ProgramFiles(x86)"] ~= "" then
            table.insert(program_files, env["ProgramFiles(x86)"])
        end
        for _, base in ipairs(program_files) do
            add_root(roots, seen, join_path(osType, base, "Gradle"), "container", "via an installer")
        end
        add_root(roots, seen, "C:\\Gradle", "container", "in C:\\Gradle")
        -- Scoop keeps each app's versions in apps\<app>\<version>: under SCOOP
        -- (else root_path of Scoop's config, else ~\scoop). A global install goes
        -- under SCOOP_GLOBAL, else under global_path of the same config, else under
        -- %ProgramData%\scoop.
        local scoop = env.SCOOP
        if scoop == nil or scoop == "" then
            scoop = settings.scoop_root_path
        end
        if (scoop == nil or scoop == "") and home ~= nil and home ~= "" then
            scoop = join_path(osType, home, "scoop")
        end
        local scoop_global = env.SCOOP_GLOBAL
        if scoop_global == nil or scoop_global == "" then
            scoop_global = settings.scoop_global_path
        end
        if scoop_global == nil or scoop_global == "" then
            local program_data = env.ProgramData
            if program_data == nil or program_data == "" then
                program_data = "C:\\ProgramData"
            end
            scoop_global = join_path(osType, program_data, "scoop")
        end
        for _, app in ipairs(SCOOP_APPS) do
            add_root(roots, seen, join_path(osType, scoop, "apps\\" .. app), "container", "via Scoop")
            add_root(roots, seen, join_path(osType, scoop_global, "apps\\" .. app), "container", "via Scoop (global)")
        end
        -- Chocolatey installs under ChocolateyInstall; C:\ProgramData\chocolatey is its default.
        local choco = env.ChocolateyInstall
        if choco ~= nil and choco ~= "" then
            add_root(roots, seen, join_path(osType, choco, "lib\\gradle\\tools"), "container", "via Chocolatey")
        end
        add_root(roots, seen, "C:\\ProgramData\\chocolatey\\lib\\gradle\\tools", "container", "via Chocolatey")
        local mise_data = mise_data_dir(osType, env, home)
        if env.MISE_INSTALLS_DIR ~= nil and env.MISE_INSTALLS_DIR ~= "" then
            add_root(
                roots,
                seen,
                join_path(osType, env.MISE_INSTALLS_DIR, "gradle"),
                "container",
                "via mise",
                MISE_ROOT
            )
        elseif mise_data ~= nil and mise_data ~= "" then
            add_root(roots, seen, join_path(osType, mise_data, "installs\\gradle"), "container", "via mise", MISE_ROOT)
        end
        local asdf_data = asdf_data_dir(osType, env, home)
        if asdf_data ~= nil and asdf_data ~= "" then
            add_root(
                roots,
                seen,
                join_path(osType, asdf_data, "installs\\gradle"),
                "container",
                "via asdf",
                { nested = true }
            )
        end
        local local_app_data = env.LOCALAPPDATA
        if (local_app_data == nil or local_app_data == "") and home ~= nil and home ~= "" then
            local_app_data = join_path(osType, home, "AppData\\Local")
        end
        if local_app_data ~= nil and local_app_data ~= "" then
            add_root(
                roots,
                seen,
                join_path(osType, local_app_data, "Microsoft\\WinGet\\Packages"),
                "container",
                "via WinGet"
            )
        end
        local user_gradle = env.GRADLE_USER_HOME
        if (user_gradle == nil or user_gradle == "") and home ~= nil and home ~= "" then
            user_gradle = join_path(osType, home, ".gradle")
        end
        if user_gradle ~= nil and user_gradle ~= "" then
            add_root(roots, seen, join_path(osType, user_gradle, "wrapper\\dists"), "wrapper", "from a Gradle wrapper")
        end
    else
        local sdkman = env.SDKMAN_DIR
        if (sdkman == nil or sdkman == "") and home ~= nil and home ~= "" then
            sdkman = join_path(osType, home, ".sdkman")
        end
        if sdkman ~= nil and sdkman ~= "" then
            add_root(roots, seen, join_path(osType, sdkman, "candidates/gradle"), "container", "via SDKMAN!")
        end
        add_root(roots, seen, "/opt/homebrew/Cellar/gradle", "container", "via Homebrew", HOMEBREW_ROOT)
        add_root(roots, seen, "/usr/local/Cellar/gradle", "container", "via Homebrew", HOMEBREW_ROOT)
        add_root(roots, seen, "/home/linuxbrew/.linuxbrew/Cellar/gradle", "container", "via Homebrew", HOMEBREW_ROOT)
        if home ~= nil and home ~= "" then
            add_root(
                roots,
                seen,
                join_path(osType, home, ".linuxbrew/Cellar/gradle"),
                "container",
                "via Homebrew",
                HOMEBREW_ROOT
            )
        end
        local mise_data = mise_data_dir(osType, env, home)
        if env.MISE_INSTALLS_DIR ~= nil and env.MISE_INSTALLS_DIR ~= "" then
            add_root(
                roots,
                seen,
                join_path(osType, env.MISE_INSTALLS_DIR, "gradle"),
                "container",
                "via mise",
                MISE_ROOT
            )
        elseif mise_data ~= nil and mise_data ~= "" then
            add_root(roots, seen, join_path(osType, mise_data, "installs/gradle"), "container", "via mise", MISE_ROOT)
        end
        local asdf_data = asdf_data_dir(osType, env, home)
        if asdf_data ~= nil and asdf_data ~= "" then
            add_root(
                roots,
                seen,
                join_path(osType, asdf_data, "installs/gradle"),
                "container",
                "via asdf",
                { nested = true }
            )
        end
        add_root(roots, seen, "/opt", "container", "in /opt")
        add_root(roots, seen, "/usr/local", "container", "in /usr/local")
        -- The Gradle manual unpacks to /opt/gradle/gradle-<version>, and on macOS
        -- to /usr/local/gradle/gradle-<version>. A home sitting in those folders
        -- itself is kept too.
        add_root(roots, seen, "/opt/gradle", "container", "in /opt/gradle")
        add_root(roots, seen, "/opt/gradle", "home", "in /opt/gradle")
        add_root(roots, seen, "/usr/local/gradle", "container", "in /usr/local/gradle")
        add_root(roots, seen, "/usr/local/gradle", "home", "in /usr/local/gradle")
        add_root(roots, seen, "/usr/share/gradle", "home", "from the system package manager")
        add_root(roots, seen, "/usr/share/java/gradle", "home", "from the Arch Linux package")
        add_root(roots, seen, "/opt/local/share/java/gradle", "home", "from the MacPorts package")
        add_root(roots, seen, "/snap/gradle/current/opt/gradle", "home", "from the snap package")
        local user_gradle = env.GRADLE_USER_HOME
        if (user_gradle == nil or user_gradle == "") and home ~= nil and home ~= "" then
            user_gradle = join_path(osType, home, ".gradle")
        end
        if user_gradle ~= nil and user_gradle ~= "" then
            add_root(roots, seen, join_path(osType, user_gradle, "wrapper/dists"), "wrapper", "from a Gradle wrapper")
        end
    end

    -- GRADLE_HOME names a Gradle home directly, as the Gradle manual suggests setting it.
    local gradle_home = env.GRADLE_HOME
    if gradle_home ~= nil and gradle_home ~= "" then
        add_root(roots, seen, gradle_home, "home", "from GRADLE_HOME")
    end

    return roots
end

return UtilSingleton
