param(
    [Parameter(Mandatory = $true)]
    [string]$Version
)

$ErrorActionPreference = "Stop"

# Normalize version to vX.Y.Z
$tag = if ($Version.StartsWith("v")) { $Version } else { "v$Version" }
$tocPath = Join-Path $PSScriptRoot "JimJimLevelingBuddy.toc"

if (-not (Test-Path -LiteralPath $tocPath)) {
    throw "JimJimLevelingBuddy.toc not found in $PSScriptRoot"
}

# Update ## Version in .toc
$toc = Get-Content -LiteralPath $tocPath -Raw
$updated = [regex]::Replace($toc, '(?m)^## Version:[^\r\n]*', "## Version: $tag")
if ($updated -ne $toc) {
    [System.IO.File]::WriteAllText($tocPath, $updated, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "Updated JimJimLevelingBuddy.toc Version to $tag"
}

Push-Location $PSScriptRoot
try {
    git add -A
    $status = git status --porcelain
    if ($status) {
        git commit -m "Release $tag"
    }

    # Create or move tag to current HEAD
    git tag -fa $tag -m "JimJimLevelingBuddy $tag"

    # Push branch and tag (triggers GitHub Actions Release workflow)
    git -c http.postBuffer=524288000 -c http.version=HTTP/1.1 push origin main
    git -c http.postBuffer=524288000 -c http.version=HTTP/1.1 push origin $tag --force
    Write-Host "`nPushed $tag! GitHub Actions is now building and publishing the release at:"
    Write-Host "https://github.com/ZyrtecJ/JimJimLevelingBuddy/actions"
} finally {
    Pop-Location
}
