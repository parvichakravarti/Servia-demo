<#
.SYNOPSIS
  Builds Servia.exe (Windows desktop launcher around the Flutter web release).

.DESCRIPTION
  Requires only Windows' built-in .NET Framework compiler (csc.exe) and the
  pre-installed Microsoft Edge WebView2 Runtime. No Visual Studio / Flutter
  Windows toolchain is needed. The WebView2 SDK package is downloaded from
  nuget.org on the first run and cached in %TEMP%.

.PARAMETER SkipWebBuild
  Reuse the existing frontend\build\web output instead of running
  `flutter build web --release`.

.PARAMETER WebView2Version
  Microsoft.Web.WebView2 NuGet package version to bundle.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File desktop\windows_webview\build.ps1
#>
param(
    [switch]$SkipWebBuild,
    [string]$WebView2Version = '1.0.4402.50'
)

$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = (Resolve-Path (Join-Path $scriptDir '..\..')).Path
$frontend = Join-Path $repoRoot 'frontend'
$webBuild = Join-Path $frontend 'build\web'
$distRoot = Join-Path $repoRoot 'dist'
$dist = Join-Path $distRoot 'Servia-win64'
$zipPath = Join-Path $distRoot 'Servia-win64.zip'
$logoPng = Join-Path $frontend 'assets\images\servia_logo.png'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$flutter = 'C:\Users\admin\Documents\flutter\bin\flutter.bat'

if (-not (Test-Path $csc)) {
    throw "csc.exe not found at $csc. A 64-bit Windows installation with .NET Framework 4.x is required."
}

Write-Host '==> Preparing Flutter web release...'
if (-not $SkipWebBuild) {
    Push-Location $frontend
    try {
        if (-not (Test-Path $flutter)) {
            $flutter = 'flutter.bat'
        }
        & $flutter build web --release
        if ($LASTEXITCODE -ne 0) { throw 'flutter build web failed.' }
    } finally {
        Pop-Location
    }
}
if (-not (Test-Path (Join-Path $webBuild 'index.html'))) {
    throw "Flutter web build not found at $webBuild. Run without -SkipWebBuild first."
}

Write-Host "==> Preparing WebView2 SDK $WebView2Version..."
$pkgRoot = Join-Path $env:TEMP 'servia_webview2_pkg'
$pkgExtract = Join-Path $pkgRoot 'x'
$coreDll = Join-Path $pkgExtract 'lib\net462\Microsoft.Web.WebView2.Core.dll'
$winFormsDll = Join-Path $pkgExtract 'lib\net462\Microsoft.Web.WebView2.WinForms.dll'
$loaderDll = Join-Path $pkgExtract 'build\native\x64\WebView2Loader.dll'
$versionMarker = Join-Path $pkgExtract '.version'
if (-not (Test-Path $coreDll) -or -not (Test-Path $versionMarker) -or
    ((Get-Content $versionMarker -Raw).Trim() -ne $WebView2Version)) {
    if (Test-Path $pkgRoot) { Remove-Item $pkgRoot -Recurse -Force }
    New-Item -ItemType Directory -Path $pkgRoot | Out-Null
    $pkgZip = Join-Path $pkgRoot 'pkg.zip'
    $url = "https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/$WebView2Version/microsoft.web.webview2.$WebView2Version.nupkg"
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    } catch { }
    Invoke-WebRequest -Uri $url -OutFile $pkgZip -UseBasicParsing
    Expand-Archive -Path $pkgZip -DestinationPath $pkgExtract -Force
    [IO.File]::WriteAllText($versionMarker, $WebView2Version)
}
if (-not (Test-Path $coreDll) -or -not (Test-Path $winFormsDll) -or -not (Test-Path $loaderDll)) {
    throw 'WebView2 SDK files were not found in the downloaded package.'
}

Write-Host '==> Assembling dist folder...'
if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
New-Item -ItemType Directory -Path $dist | Out-Null

Copy-Item $coreDll $dist
Copy-Item $winFormsDll $dist
Copy-Item $loaderDll $dist

$webDest = Join-Path $dist 'web'
Copy-Item $webBuild $webDest -Recurse

# --- Generate a multi-resolution servia.ico from the brand logo -----------
Write-Host '==> Generating application icon...'
Add-Type -AssemblyName System.Drawing
$iconPath = Join-Path $dist 'servia.ico'
$sizes = @(16, 24, 32, 48, 64, 128, 256)
$frames = New-Object System.Collections.Generic.List[byte[]]
$srcImage = [System.Drawing.Image]::FromFile($logoPng)
try {
    foreach ($s in $sizes) {
        $bmp = New-Object System.Drawing.Bitmap($s, $s, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.DrawImage($srcImage, 0, 0, $s, $s)
        $g.Dispose()
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $frames.Add($ms.ToArray())
        $ms.Dispose()
        $bmp.Dispose()
    }
} finally {
    $srcImage.Dispose()
}
$fs = [System.IO.File]::Create($iconPath)
$bw = New-Object System.IO.BinaryWriter($fs)
try {
    $bw.Write([uint16]0)                       # reserved
    $bw.Write([uint16]1)                       # type: icon
    $bw.Write([uint16]$sizes.Count)            # image count
    $offset = 6 + (16 * $sizes.Count)
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $s = $sizes[$i]
        $dim = if ($s -ge 256) { 0 } else { $s }
        $bw.Write([byte]$dim)                  # width
        $bw.Write([byte]$dim)                  # height
        $bw.Write([byte]0)                     # palette count
        $bw.Write([byte]0)                     # reserved
        $bw.Write([uint16]1)                   # planes
        $bw.Write([uint16]32)                  # bits per pixel
        $bw.Write([uint32]$frames[$i].Length)  # bytes in resource
        $bw.Write([uint32]$offset)             # offset
        $offset += $frames[$i].Length
    }
    foreach ($frame in $frames) { $bw.Write($frame) }
} finally {
    $bw.Close()
    $fs.Close()
}
# Keep the icon beside the exe so the window and taskbar can load it at runtime.
Copy-Item $iconPath (Join-Path $scriptDir 'servia.ico') -Force

# --- Compile the launcher --------------------------------------------------
Write-Host '==> Compiling Servia.exe...'
$programCs = Join-Path $scriptDir 'Program.cs'
$manifest = Join-Path $scriptDir 'app.manifest'
$exePath = Join-Path $dist 'Servia.exe'

& $csc /nologo /target:winexe /platform:x64 /optimize+ /warn:4 `
    "/win32icon:$iconPath" "/win32manifest:$manifest" "/out:$exePath" `
    /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll `
    "/r:$coreDll" "/r:$winFormsDll" `
    $programCs
if ($LASTEXITCODE -ne 0) { throw "csc.exe failed with exit code $LASTEXITCODE." }

# --- Package ---------------------------------------------------------------
Write-Host '==> Creating Servia-win64.zip...'
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path $dist -DestinationPath $zipPath -CompressionLevel Optimal

$exeItem = Get-Item $exePath
$zipItem = Get-Item $zipPath
Write-Host ''
Write-Host "Done."
Write-Host ("  EXE: {0} ({1:N0} bytes)" -f $exeItem.FullName, $exeItem.Length)
Write-Host ("  ZIP: {0} ({1:N1} MB)" -f $zipItem.FullName, ($zipItem.Length / 1MB))
