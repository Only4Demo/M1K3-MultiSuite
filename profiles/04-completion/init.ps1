if (Get-Module -ListAvailable -Name PSReadLine) {
Import-Module PSReadLine
$psrlParams = (Get-Command Set-PSReadLineOption -ErrorAction SilentlyContinue).Parameters
if ($psrlParams -and $psrlParams.ContainsKey("PredictionSource")) {
    Set-PSReadLineOption -PredictionSource HistoryAndPlugin -ErrorAction SilentlyContinue
}
if ($psrlParams -and $psrlParams.ContainsKey("PredictionViewStyle")) {
    Set-PSReadLineOption -PredictionViewStyle ListView -ErrorAction SilentlyContinue
}
Set-PSReadLineOption -EditMode Windows
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
}
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
Invoke-Expression (& { (zoxide init powershell | Out-String) })
}
