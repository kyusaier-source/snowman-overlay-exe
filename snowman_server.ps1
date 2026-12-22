$port = 8000
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")
$listener.Start()

$events = New-Object System.Collections.Generic.List[object]
$seq = 0
$maxEvents = 200

$cfgFile = Join-Path $root "tikfinity_cfg.json"
$latestTikFinityCfg = $null
if (Test-Path $cfgFile -PathType Leaf) {
    try {
        $latestTikFinityCfg = Get-Content -Path $cfgFile -Raw -Encoding UTF8 | ConvertFrom-Json
        Write-Host "Loaded saved TikFinity config from $cfgFile"
    } catch {
        Write-Host "Warning: Could not parse $cfgFile"
    }
}

function Get-ContentType($path) {
    switch ([System.IO.Path]::GetExtension($path).ToLower()) {
        ".html" { return "text/html; charset=utf-8" }
        ".htm"  { return "text/html; charset=utf-8" }
        ".js"   { return "application/javascript; charset=utf-8" }
        ".css"  { return "text/css; charset=utf-8" }
        ".json" { return "application/json; charset=utf-8" }
        ".png"  { return "image/png" }
        ".jpg"  { return "image/jpeg" }
        ".svg"  { return "image/svg+xml" }
        ".mp3"  { return "audio/mpeg" }
        ".wav"  { return "audio/wav" }
        default { return "application/octet-stream" }
    }
}

Write-Host "Server running at http://localhost:$port/"

try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        $req = $ctx.Request
        $res = $ctx.Response

        $res.Headers.Add("Access-Control-Allow-Origin", "*")
        $res.Headers.Add("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        $res.Headers.Add("Access-Control-Allow-Headers", "Content-Type")

        if ($req.HttpMethod -eq "OPTIONS") {
            $res.StatusCode = 204
            $res.Close()
            continue
        }

        $urlPath = $req.Url.AbsolutePath

        if ($urlPath -eq "/api/push" -and $req.HttpMethod -eq "POST") {
            $reader = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
            $body = $reader.ReadToEnd()
            $reader.Close()
            try {
                $obj = $body | ConvertFrom-Json
                if ($null -ne $obj.payload -and $obj.payload.type -eq "tikfinity_cfg") {
                    $latestTikFinityCfg = $obj.payload
                    try {
                        $cfgJson = $latestTikFinityCfg | ConvertTo-Json -Depth 10
                        [System.IO.File]::WriteAllText($cfgFile, $cfgJson, [System.Text.Encoding]::UTF8)
                    } catch {}
                }
                $seq++
                $events.Add([PSCustomObject]@{
                    seq      = $seq
                    senderId = $obj.senderId
                    payload  = $obj.payload
                })
                if ($events.Count -gt $maxEvents) {
                    $events.RemoveAt(0)
                }
                $bytes = [System.Text.Encoding]::UTF8.GetBytes("{`"ok`":true,`"seq`":$seq}")
                $res.ContentType = "application/json; charset=utf-8"
                $res.OutputStream.Write($bytes, 0, $bytes.Length)
            } catch {
                $res.StatusCode = 400
            }
            $res.Close()
            continue
        }

        if ($urlPath -eq "/api/poll" -and $req.HttpMethod -eq "GET") {
            $since = 0
            [int]::TryParse($req.QueryString["since"], [ref]$since) | Out-Null
            $newEvents = New-Object System.Collections.Generic.List[object]
            if ($since -eq 0 -and $null -ne $latestTikFinityCfg) {
                $newEvents.Add([PSCustomObject]@{
                    seq      = 0
                    senderId = "server"
                    payload  = $latestTikFinityCfg
                })
            }
            foreach ($ev in $events) {
                if ($ev.seq -gt $since) {
                    $newEvents.Add($ev)
                }
            }
            $json = @{
                latest = $seq
                events = $newEvents
            } | ConvertTo-Json -Depth 10 -Compress
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
            $res.ContentType = "application/json; charset=utf-8"
            $res.Headers.Add("Cache-Control", "no-store")
            $res.OutputStream.Write($bytes, 0, $bytes.Length)
            $res.Close()
            continue
        }

        if ($urlPath -eq "/") { $urlPath = "/index.html" }
        $relPath = $urlPath.TrimStart("/").Replace("/", "\")
        $filePath = Join-Path $root $relPath

        if ((Test-Path $filePath -PathType Leaf)) {
            $bytes = [System.IO.File]::ReadAllBytes($filePath)
            $res.ContentType = Get-ContentType $filePath
            $res.ContentLength64 = $bytes.Length
            $res.OutputStream.Write($bytes, 0, $bytes.Length)
        } else {
            $res.StatusCode = 404
        }
        $res.Close()
    }
} finally {
    $listener.Stop()
}
