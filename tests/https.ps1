# No Windows stores, account variables or real Tomcat configurations are touched.
$ErrorActionPreference = 'Stop'
$package = Join-Path (Split-Path -Parent $PSScriptRoot) 'packages/leohub-https'
. (Join-Path $package 'tomcat.ps1')
. (Join-Path $package 'java-options.ps1')
$temp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
[IO.Directory]::CreateDirectory($temp) | Out-Null
try {
    $path = Join-Path $temp 'server.xml'
    [IO.File]::WriteAllText($path, '<Server><Service name="Catalina"><!-- sample --><Connector port="8009" protocol="AJP/1.3"/><Connector port="80"/><Connector port="443" SSLEnabled="true"><SSLHostConfig/></Connector><Engine name="Catalina"/></Service></Server>')
    Set-TomcatConnectors $path
    $xml = [xml][IO.File]::ReadAllText($path)
    if (($xml.Server.Service.Connector.port -join ',') -ne '8009,8080,8443' -or !$xml.SelectSingleNode('//Engine') -or !$xml.SelectSingleNode('//comment()[.=" sample "]')) { throw 'Connector replacement damaged server.xml' }
    if ($xml.SelectSingleNode('//Certificate').certificateKeystorePasswordFile -ne 'C:\SSL\anteniacert.pass') { throw 'Wrong password file' }
    $before = [IO.File]::ReadAllText($path)
    Set-TomcatConnectors $path
    if ([IO.File]::ReadAllText($path) -cne $before) { throw 'Duplicate or unstable connector block' }
    $flags = Merge-JavaTrustOptions '-Xmx1g -Dapp="a b" -Djavax.net.ssl.trustStore="old path" -Djavax.net.ssl.trustStorePassword=old'
    if ($flags -cne '-Xmx1g -Dapp="a b" -Djavax.net.ssl.trustStore="C:\SSL\java-trust.jks" -Djavax.net.ssl.trustStoreType=JKS -Djavax.net.ssl.trustStorePassword=changeit') { throw 'Unexpected Java options' }
    if ((Merge-JavaTrustOptions $flags) -cne $flags) { throw 'Non-idempotent Java options' }
    Write-Output 'HTTPS connector and Java option checks passed.'
} finally { Remove-Item -Recurse -Force -LiteralPath $temp }
