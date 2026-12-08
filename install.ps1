$source = Join-Path $PSScriptRoot "NodeReq"
$target = "D:\Games\World of Warcraft\_forever_\Interface\AddOns\NodeReq"

if (-not $target.EndsWith("\AddOns\NodeReq")) {
	Write-Error "Refusing to write outside AddOns\NodeReq"
	exit 1
}

robocopy $source $target /MIR /NFL /NDL /NJH /NP | Out-Null
if ($LASTEXITCODE -ge 8) {
	Write-Error "robocopy failed with code $LASTEXITCODE"
	exit 1
}
Write-Output "Installed to $target"
