# Registers a Windows scheduled task that runs the PS5 stock check every 5 minutes,
# every day between $startAt and $startAt + $hours (default 5 AM to 5 PM), while you're
# logged in and the computer is awake. Outside those hours nothing runs.
# Change the two settings below and re-run this script to update the task.
# Turn off / on:  Disable-ScheduledTask / Enable-ScheduledTask -TaskName "PS5 Stock Watch"
# Remove it:      Unregister-ScheduledTask -TaskName "PS5 Stock Watch" -Confirm:$false

$startAt = "5:00 AM"   # first check of the day
$hours = 12            # keep checking for this many hours (5 AM + 12 h = 5 PM)

$ErrorActionPreference = "Stop"
$taskName = "PS5 Stock Watch"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$script = Join-Path $here "ps5_watch.py"

# pythonw.exe runs Python without opening a console window
$python = (Get-Command python).Source
$pythonw = Join-Path (Split-Path $python) "pythonw.exe"
if (-not (Test-Path $pythonw)) { throw "pythonw.exe not found next to $python" }

$action = New-ScheduledTaskAction -Execute $pythonw -Argument "`"$script`"" -WorkingDirectory $here
# A daily trigger can't take a repetition directly in Windows PowerShell 5.1, so borrow one.
$trigger = New-ScheduledTaskTrigger -Daily -At $startAt
$trigger.Repetition = (New-ScheduledTaskTrigger -Once -At $startAt `
    -RepetitionInterval (New-TimeSpan -Minutes 5) -RepetitionDuration (New-TimeSpan -Hours $hours)).Repetition
# StartWhenAvailable: if the laptop was asleep at 5 AM, start as soon as it wakes up.
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings `
    -Description "Checks Canadian retailers for PS5 stock and sends an ntfy alert." -Force | Out-Null

$end = ([datetime]$startAt).AddHours($hours).ToString("h:mm tt")
Write-Host "Scheduled task '$taskName' installed: every 5 minutes from $startAt to $end daily, using $pythonw"
