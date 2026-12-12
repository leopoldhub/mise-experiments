function Set-TomcatConnectors([string]$Path) {
    $doc = [Xml.XmlDocument]::new()
    $doc.XmlResolver = $null
    $doc.PreserveWhitespace = $true
    $doc.Load($Path)
    $services = @($doc.SelectNodes('/Server/Service'))
    $http = @($doc.SelectNodes('/Server/Service/Connector') | Where-Object {
        $protocol = $_.GetAttribute('protocol')
        -not $protocol -or $protocol -match '^(HTTP/1\.1|org\.apache\.coyote\.http11\..+)$' -or
            $_.GetAttribute('scheme') -eq 'https' -or $_.GetAttribute('SSLEnabled') -eq 'true'
    })
    $begin = @($doc.SelectNodes('/Server/Service/comment()[normalize-space(.)="leohub:tomcat:https:begin"]'))
    $end = @($doc.SelectNodes('/Server/Service/comment()[normalize-space(.)="leohub:tomcat:https:end"]'))
    if ($begin.Count -ne $end.Count -or $begin.Count -gt 1) { throw "Invalid LeoHub markers in $Path" }
    if ($begin.Count) { $service = $begin[0].ParentNode }
    elseif ($http.Count) { $service = $http[0].ParentNode }
    elseif ($services.Count -eq 1) { $service = $services[0] }
    else { throw "Cannot choose a Service for ports 8080/8443 in $Path" }
    if (@($http | Where-Object { $_.ParentNode -ne $service }).Count) {
        throw "HTTP connectors span multiple Services in $Path; cannot assign the same ports to each"
    }
    $remove = @($http)
    if ($begin.Count) {
        $anchor = $begin[0]
        $node = $anchor
        while ($node -and $node -ne $end[0]) {
            # Never discard unrelated elements inserted between the markers.
            if ($node.NodeType -eq 'Whitespace' -or $node -eq $anchor) { $remove += $node }
            $node = $node.NextSibling
        }
        if (-not $node) { throw "Unmatched LeoHub end marker in $Path" }
        $remove += $node
    } elseif ($http.Count) { $anchor = $http[0] }
    else { $anchor = $service.SelectSingleNode('Engine') }

    $before = $doc.OuterXml
    $block = $doc.CreateDocumentFragment()
    $block.InnerXml = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'connectors.xml')).Trim()
    [void]$service.InsertBefore($block, $anchor)
    foreach ($node in $remove) { [void]$service.RemoveChild($node) }
    if ($doc.OuterXml -ceq $before) { return }
    $tmp = "$Path.$([guid]::NewGuid()).tmp"
    try {
        $doc.Save($tmp)
        [IO.File]::Replace($tmp, $Path, [NullString]::Value)
        Write-Host "Updated $Path"
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}

function Get-TomcatConfigs {
    $json = & mise ls --installed --json tomcat
    if ($LASTEXITCODE) { throw 'Could not enumerate mise Tomcat installations' }
    $homes = foreach ($install in (($json -join "`n") | ConvertFrom-Json)) {
        $install.install_path
        # Aqua archives may keep their apache-tomcat-<version> top directory.
        Get-ChildItem -LiteralPath $install.install_path -Directory | ForEach-Object FullName
    }
    if (Test-Path -LiteralPath 'C:\tools') {
        $homes = @($homes) + @(Get-ChildItem -LiteralPath 'C:\tools' -Directory | Where-Object {
            Test-Path -LiteralPath (Join-Path $_.FullName 'bin/catalina.bat')
        } | ForEach-Object FullName)
    }
    $homes | Where-Object { $_ } | ForEach-Object {
        $xml = Join-Path $_ 'conf/server.xml'
        if ([IO.File]::Exists($xml)) { $xml }
    } | Sort-Object -Unique
}
