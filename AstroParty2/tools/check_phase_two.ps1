param(
    [string]$Godot = "godot",
    [switch]$Graphics,
    [switch]$CaptureAudio,
    [switch]$Exclusive
)

$ErrorActionPreference = "Stop"
$project = Split-Path $PSScriptRoot -Parent
function Invoke-GodotTest([string]$Name, [string]$Expected, [string[]]$Options, [string[]]$UserOptions = @()) {
    $arguments = @("--path", $project, "--quit-after", "1800", "--script", "res://tests/$Name.gd") + $Options
    if ($UserOptions.Count) { $arguments += @("--") + $UserOptions }
    $output = & $Godot @arguments 2>&1
    $code = $LASTEXITCODE
    $report = $output -join [Environment]::NewLine
    Write-Output $report
    if ($code -ne 0 -or $report -match "ERROR:|SCRIPT ERROR|leaked" -or $report -notmatch $Expected) {
        throw "$Name failed or did not complete (exit $code)"
    }
}

$fixed = @("--headless", "--fixed-fps", "60")
Invoke-GodotTest "run_tests" "Foundation smoke checks passed" $fixed
Invoke-GodotTest "sprint_one" "Sprint 1 failures: 0" $fixed
Invoke-GodotTest "phase_two" "Phase 2 checks=[1-9][0-9]* failures=0" $fixed
Invoke-GodotTest "phase_two_soak" "Soak failures=0" $fixed
Invoke-GodotTest "phase_three" "Phase 3 checks=[1-9][0-9]* failures=0" $fixed
Invoke-GodotTest "phase_four" "Phase 4 checks=[1-9][0-9]* failures=0" $fixed
Invoke-GodotTest "phase_five" "Phase 5 checks=[1-9][0-9]* failures=0" $fixed
Invoke-GodotTest "phase_six" "Phase 6 checks=[1-9][0-9]* failures=0" $fixed
Invoke-GodotTest "phase_seven" "Phase 7 checks=[1-9][0-9]* failures=0" $fixed
Invoke-GodotTest "phase_eight" "Phase 8 checks=[1-9][0-9]* failures=0" $fixed
if ($CaptureAudio) {
    Invoke-GodotTest "phase_eight" "Phase 8 checks=[1-9][0-9]* failures=0" @("--resolution","960x540") @("--capture")
}
if ($Graphics) {
    Invoke-GodotTest "movement" "Movement failures: 0" @("--resolution","960x540")
    foreach ($size in @("1280x720","1680x720")) {
        $pattern = $size.Replace("x",", ")
        Invoke-GodotTest "phase_two_ui" "UI \($pattern\) failures=0" @("--resolution",$size)
        Invoke-GodotTest "phase_six_ui" "TeamUI \($pattern\) failures=0" @("--resolution",$size)
        Invoke-GodotTest "phase_seven_ui" "Phase7UI \($pattern\) checks=[1-9][0-9]* failures=0" @("--resolution",$size)
    }
    if ($Exclusive) {
        Invoke-GodotTest "phase_two_ui" "UI \(1920, 1080\) failures=0" @("--fullscreen") @("--exclusive")
        Invoke-GodotTest "phase_six_ui" "TeamUI \(1920, 1080\) failures=0" @("--fullscreen") @("--exclusive")
        Invoke-GodotTest "phase_seven_ui" "Phase7UI \(1920, 1080\) checks=[1-9][0-9]* failures=0" @("--fullscreen") @("--exclusive")
        Invoke-GodotTest "phase_two_render" "Render failures=0" @("--fullscreen") @("--exclusive")
    } else {
        Invoke-GodotTest "phase_two_render" "Render failures=0" @("--resolution","1280x720")
    }
}
