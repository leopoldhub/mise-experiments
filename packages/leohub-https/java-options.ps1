function Merge-JavaTrustOptions([string]$Old) {
    $wanted = '-Djavax.net.ssl.trustStore="C:\SSL\java-trust.jks" -Djavax.net.ssl.trustStoreType=JKS -Djavax.net.ssl.trustStorePassword=changeit'
    # Keep unrelated flags, including quoted values containing spaces.
    $tokens = [regex]::Matches($Old, '(?:[^\s"'']+|"[^"]*"|''[^'']*'')+')
    $other = foreach ($token in $tokens) {
        if ($token.Value.Trim('"', "'") -cnotmatch '^-Djavax\.net\.ssl\.(trustStore|trustStoreType|trustStorePassword)=') { $token.Value }
    }
    return (@($other) + $wanted -join ' ').Trim()
}
