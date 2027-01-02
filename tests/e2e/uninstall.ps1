# Copyright 2026 Han Li and contributors
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# This test starts a real daemon. Keep its registry separate from other builds.
param([Parameter(Mandatory)][string]$TestRoot)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
if (Test-Path -LiteralPath $TestRoot) { throw 'TestRoot must be a new directory' }
New-Item -ItemType Directory -Path $TestRoot | Out-Null
$env:VFOX_HOME = Join-Path $TestRoot 'vfox home'
$env:GRADLE_USER_HOME = Join-Path $TestRoot 'gradle-user-home'
$env:HOME = Join-Path $TestRoot 'home'
$env:USERPROFILE = $env:HOME
New-Item -ItemType Directory -Path $env:HOME | Out-Null
# vfox 1.1.0 expects the plugin parent to exist under an isolated VFOX_HOME.
New-Item -ItemType Directory -Path (Join-Path $env:VFOX_HOME 'plugin') | Out-Null

$zip = Join-Path $TestRoot 'gradle.zip'
python -m zipfile -c $zip metadata.lua hooks lib
Push-Location $TestRoot
try {
    vfox add gradle --source $zip
    vfox install -y gradle@8.10
    Set-Content -LiteralPath settings.gradle -Value "rootProject.name = 'uninstall-test'"
    vfox exec gradle@8.10 -- gradle help --daemon
    $status = vfox exec gradle@8.10 -- gradle --status
    $ids = @($status | ForEach-Object { if ($_ -match '^\s*(\d+)\s+IDLE\b') { [int]$Matches[1] } })
    if ($ids.Count -ne 1) { throw "Expected one private idle daemon: $status" }

    vfox uninstall gradle@8.10
    # On POSIX an in-use jar can be unlinked, so uninstall alone does not prove
    # the hook ran. Check that the daemon from this build actually exited.
    $until = [DateTime]::UtcNow.AddSeconds(30)
    while ((Get-Process -Id $ids[0] -ErrorAction SilentlyContinue) -and [DateTime]::UtcNow -lt $until) {
        Start-Sleep -Milliseconds 200
    }
    if (Get-Process -Id $ids[0] -ErrorAction SilentlyContinue) { throw 'Gradle daemon still running' }
    if (Test-Path (Join-Path $env:VFOX_HOME 'cache/gradle/v-8.10')) { throw 'Version still installed' }
} finally {
    # Only this fixture's registry, in case a failed assertion left its daemon running.
    if (Test-Path (Join-Path $env:VFOX_HOME 'cache/gradle/v-8.10')) {
        try { vfox exec gradle@8.10 -- gradle --stop } catch { Write-Warning "Fixture cleanup: $_" }
    }
    Pop-Location
}
