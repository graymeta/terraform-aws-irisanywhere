Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Information -eventid 1000 -message "Initiate Cloud Init..."
#Retrieve and prepare Secrets 
    $MaxSessions = "${ia_max_sessions}"
    $keepalivetimeout = "${ia_keepalivetimeout}"
    $certcrtarn = "${ia_cert_crt_arn}"
    $certkeyarn = "${ia_cert_key_arn}"
    $iasecretarn = "${ia_secret_arn}"
    $iadomain = "${ia_domain}"
    $search_enabled = "${search_enabled}"
    $ia_video_bitrate = "${ia_video_bitrate}"
    $ia_video_codec = "${ia_video_codec}"
    $s3_enterprise = "${s3_enterprise}"
    $haproxy = "${haproxy}"
    $saml_enabled = "${saml_enabled}"
    $saml_cert_secret_arn = "${saml_cert_secret_arn}"
    $disk_data_size = "${disk_data_size}"
    $otlp_enabled = "${otlp_enabled}"
    $otlp_agent_gateway_endpoint = "${otlp_exporter_destination}"
    #$wasabi = "${wasabi}"
    #Retrieve and prepare Secrets
    try {
        $secretdata = get-SECsecretValue $iasecretarn ; $secretdata=$secretdata.secretstring | convertfrom-json
        #Set init variables
        $admin_customer_id      = $secretdata.admin_customer_id
        $admin_db_id            = $secretdata.admin_db_id
        $admin_db_pw            = $secretdata.admin_db_pw
        $admin_server           = $secretdata.admin_server
        $okta_issuer            = $secretdata.okta_issuer
        $okta_clientid	        = $secretdata.okta_clientid
        $okta_redirecturi       = $secretdata.okta_redirecturi
        $okta_scope             = $secretdata.okta_scope
        $os_endpoint            = $secretdata.os_endpoint
        $os_region              = $secretdata.os_region
        $saml_uniqueid          = $secretdata.saml_uniqueid
        $saml_displayname       = $secretdata.saml_displayname
        $saml_entryPoint        = $secretdata.saml_entryPoint
        $saml_samlissuer        = $secretdata.saml_samlissuer
        $saml_acsUrlBasePath    = $secretdata.saml_acsUrlBasePath
        $saml_acsUrlRelativePath = $secretdata.saml_acsUrlRelativePath
        $rfm_filters             = $secretdata.rfm_filters
        #$otlp_agent_gateway_endpoint = $secretdata.otlp_agent_gateway_endpoint
        #$wasabi_access_key       = $secretdata.wasabi_access_key
        #$wasabi_secret_access_key= $secretdata.wasabi_secret_access_key
        #$wasabi_endpoint         = $secretdata.wasabi_endpoint
        #$wasabi_region            = $secretdata.wasabi_region
        #$wasabi_buckets          = $secretdata.wasabi_buckets
    }
    catch {
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Error -eventid 1001 -message "Exception accessing secret $iasecretarn"
    }


    try {
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Information -eventid 1000 -message "Initiate local_init... "
        & "C:\ProgramData\GrayMeta\launch\scripts\local_init_enterprise_rclone.ps1"
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Information -eventid 1000 -message "Completed local_init"
    } catch {
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType `
        Error -eventid 1002 -message "Exception executing local_init_enterprise_rclone.ps1: $_"
    }
%{ if turn_enabled ~}

#TURN relay: give the browser the TURN servers through config.json Webrtc.PeerConfig (runs after set-configfile.ps1).
#Iris applies PeerConfig to its own side too, so never add iceTransportPolicy here: "relay" leaves Iris with no address to offer.
    try {
        $turnsecret = (Get-SECSecretValue -SecretId "${turn_secret_arn}").SecretString | ConvertFrom-Json
        $turnurls = [string[]]("${turn_urls}".Split(","))
        $iaconfigpath = "$env:PUBLIC\Documents\GrayMeta\Iris Anywhere\config.json"
        $iaconfig = Get-Content -Path $iaconfigpath -Raw | ConvertFrom-Json
        $iceserver = [pscustomobject]@{ urls = $turnurls; username = $turnsecret.username; credential = $turnsecret.password }
        $iaconfig.Webrtc | Add-Member -NotePropertyName PeerConfig -NotePropertyValue ([pscustomobject]@{ iceServers = @($iceserver) }) -Force
        $iaconfig | ConvertTo-Json -Depth 50 | Set-Content -Path "$iaconfigpath.tmp" -Encoding UTF8
        Move-Item -Force -Path "$iaconfigpath.tmp" -Destination $iaconfigpath
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Information -eventid 1000 -message "TURN relay written to config.json: $($turnurls -join ' ')"
    } catch {
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Error -eventid 1003 -message "Exception writing TURN relay to config.json: $_"
    }
#Iris also tries the TURN servers for its own side of the connection. From a private subnet that only reaches the public
#relay through NAT, where it is blocked, and can delay opening a file. Resolve the TURN hostname to this box for Iris's
#own lookups so those attempts fail at once and never leave the instance. Browsers are unaffected.
    try {
        $hostsfile = "$env:SystemRoot\System32\drivers\etc\hosts"
        $turnhosts = [string[]]("${turn_urls}".Split(",")) | ForEach-Object { ($_ -split '[:?]')[1] } | Select-Object -Unique
        foreach ($turnhost in $turnhosts) {
            if ($turnhost -match '^[0-9.]+$') { continue }
            if (-not (Select-String -Path $hostsfile -Pattern ("\s" + [regex]::Escape($turnhost) + "\s*$") -Quiet)) {
                Add-Content -Path $hostsfile -Value "`r`n127.0.0.1 $turnhost" -Encoding ASCII
            }
        }
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Information -eventid 1000 -message "TURN hostname(s) pointed at 127.0.0.1 for Iris's own lookups: $($turnhosts -join ' ')"
    } catch {
        Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Error -eventid 1003 -message "Exception adding TURN hosts entry: $_"
    }
%{ endif }
#Start SSM Service
Set-Service -Name AmazonSSMAgent -StartupType Automatic ; Start-Service AmazonSSMAgent

#Update Instance
$instanceid = Get-MetaData -MetaDataType "instanceId"

[System.Environment]::SetEnvironmentVariable('INSTANCE_ID', $instanceid, [System.EnvironmentVariableTarget]::Machine)
[System.Environment]::SetEnvironmentVariable('INSTANCE_NAME', "${name}-$instanceid", [System.EnvironmentVariableTarget]::Machine)

Import-Module -Name AWSPowerShell #deprecated
#Import-Module AWS.Tools.S3  -ErrorAction Stop
#Import-Module AWS.Tools.EC2 -ErrorAction Stop


$tag = New-Object Amazon.EC2.Model.Tag
$tag.Key = "Name"
$tag.Value = "${name}-$instanceid"
New-EC2Tag -Resource $instanceid -Tag $tag

Rename-Computer -NewName $instanceid -force
Write-EventLog -LogName IrisAnywhere -source IrisAnywhere -EntryType Information -eventid 1000 -message "Cloud Init Complete - Restarting EC2 Instance"