$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
New-Item -ItemType Directory SnowView -Force | Out-Null
Invoke-WebRequest https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/1.0.2903.40/microsoft.web.webview2.1.0.2903.40.nupkg -OutFile web.zip -UseBasicParsing
Expand-Archive web.zip -DestinationPath sdk -Force
Copy-Item sdk/lib/net462/*Core.dll,sdk/lib/net462/*WinForms.dll,sdk/build/native/x64/WebView2Loader.dll,sdk/LICENSE.txt SnowView
Invoke-WebRequest https://cdn.jsdelivr.net/npm/hls.js@1.6.13/dist/hls.min.js -OutFile hls.js -UseBasicParsing
Invoke-WebRequest https://cdn.jsdelivr.net/npm/hls.js@1.6.13/LICENSE -OutFile SnowView/HLS-LICENSE.txt -UseBasicParsing
& "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /win32icon:snow.ico /target:winexe /platform:x64 /out:SnowView\SnowView.exe /r:System.Net.Http.dll /r:SnowView\Microsoft.Web.WebView2.Core.dll /r:SnowView\Microsoft.Web.WebView2.WinForms.dll /resource:index.html /resource:data.js /resource:app.js /resource:hls.js SnowView.cs


