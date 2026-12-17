# Makes the local Flutter, adb and Go available in the current PowerShell window only.
# Usage, from the project folder:  . .\tools\env.ps1
$env:PATH = "$PSScriptRoot\flutter\bin;$PSScriptRoot\platform-tools;$PSScriptRoot\go\bin;$env:PATH"
