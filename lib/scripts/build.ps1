param(
    [string]$Arg = ''
)

# Fold6 自用构建固定版本号：
# 包名不变 + 签名不变 + versionCode 不变，任意两次构建都能互相覆盖安装（升级或回退），不会清除应用数据。
# 不要把 versionCode 改回按提交数自增，否则系统会把旧包当成“降级”而拒绝安装。
$FixedAndroidVersionCode = 20261223
$FixedAndroidVersionSuffix = '-fold6'

try {
    $versionName = $null
    $isAndroid = $Arg -eq 'android'

    $commitHash = (git rev-parse HEAD).Trim()
    $versionCode = if ($isAndroid) { $FixedAndroidVersionCode } else { [int](git rev-list --count HEAD).Trim() }

    $updatedContent = foreach ($line in (Get-Content -Path 'pubspec.yaml' -Encoding UTF8)) {
        if ($line -match '^\s*version:\s*([\d\.]+)') {
            $versionName = $matches[1]
            if ($isAndroid) {
                $versionName += $FixedAndroidVersionSuffix
            }
            "version: $versionName+$versionCode"
        }
        else {
            $line
        }
    }

    if ($null -eq $versionName) {
        throw 'version not found'
    }

    $updatedContent | Set-Content -Path 'pubspec.yaml' -Encoding UTF8

    $buildTime = [int]([DateTimeOffset]::Now.ToUnixTimeSeconds())

    $data = @{
        'pili.name' = $versionName
        'pili.code' = $versionCode
        'pili.hash' = $commitHash
        'pili.time' = $buildTime
    }

    $data | ConvertTo-Json -Compress | Out-File 'pili_release.json' -Encoding UTF8

    Add-Content -Path $env:GITHUB_ENV -Value "version=$versionName+$versionCode"
}
catch {
    Write-Error "Prebuild Error: $($_.Exception.Message)"
    exit 1
}
