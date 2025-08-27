# define runtime parameters
[CmdletBinding(DefaultParametersetName='None')]
param (
    [Parameter(ParameterSetName='test',Mandatory=$false)][switch]$test,
    [Parameter(ParameterSetName='test',Mandatory=$true)][string]$dfe_exe = "D:\NextGen\DynamicFormsExchange\NextGen.DynamicForms.Exchange.exe",
    [Parameter(ParameterSetName='test',Mandatory=$true)][string]$config
)

$ParamSetName = $PSCmdlet.ParameterSetName

# start global logging
$log_file = $PSScriptRoot + '\dfe.log'
Start-Transcript -Path $log_file -Append -IncludeInvocationHeader

# create parameters based on location
$temp_dir = $PSScriptRoot + '\temp'

# get configuration files from conf directory.  If $test switch is set, get the config file from the parameter set
if ($test) {
    $configuration_files = Get-Item -Path $config
} else {
    $conf_dir = $PSScriptRoot + '\conf'
    $configuration_files = Get-ChildItem -Path $conf_dir -Filter "*.conf"
}

# set path of DFE exeuctable.  If $test switch is not set, the exe file will be the default.  This is technically redundant, but I'm keeping it here so I'm not relying on the parameter section for this value.
if ($test) {
    $dfe_exe = $dfe_exe
} else {
    $dfe_exe = "D:\NextGen\DynamicFormsExchange\NextGen.DynamicForms.Exchange.exe"
}

# define standard arguments for DFE command
# if test is true, add /bypassdataupdate /bypassimageupdate so that nothing is changed in dynamic forms
if ($Test) {
    $standard_args = '/sl ' + $temp_dir + ' /imageprefix "dfe_" /color /bypassdataupdate /bypassimageupdate /uniqueattachmentfilenames /donotresizeimageattachments /donotresizepdfattachments /datafilename "dfe_{date:yyyyMMdd_HHmm}.csv" /silent'
} else {
    $standard_args = '/sl ' + $temp_dir + ' /imageprefix "dfe_" /color /uniqueattachmentfilenames /donotresizeimageattachments /donotresizepdfattachments /datafilename "dfe_{date:yyyyMMdd_HHmm}.csv" /silent'
}

# for each configuration file, import the configuration, create the dfe command, and execute it.
foreach ($conf in $configuration_files) {

    try {
        ## Create DFE command, run it, clean up, move to dl-folder
        # make transcript filename and log folder
        $name = "dfe_" + $(get-date -Format "yyyyMMdd_HHmm") + ".log"
        New-Item -Path $temp_dir -Name "dfe_log" -ItemType Directory

        # Start-Transcript -Path "$PSScriptRoot\temp\dfe_log\$name" -IncludeInvocationHeader

        Import-ConfigFile -ConfigFilePath $conf.FullName -Format Json -Verbose

        # create DFE command
        if ($test) {
            # use directory of configuration file when testing
            $custom_args = '/i ' + $guid + ' /iss ' + '"' + $conf.DirectoryName + '\' + $xslt + '"'
        } else {
            # use conf directory where script is running from
            $custom_args = '/i ' + $guid + ' /iss ' + '"' + $PSScriptRoot + '\conf\' + $xslt + '"'
        }
        
        # Convert True/False parameters to Boolean
        $append_attachments = [System.Convert]::ToBoolean($append_attachments)
        $human_readable_date = [System.Convert]::ToBoolean($human_readable_date)

        # optional parameters 
        if ($dl_status) {
            $custom_args = $custom_args + ' /statuses ' + $dl_status
        }
    
        if ($update_status) {
            $custom_args = $custom_args + ' /updateformstatus /updatedformstatusvalue ' + $update_status
        }
        
        if ($human_readable_date) {
            $datestamp = get-date -UFormat "%Y%m%d%H%M%S"
        } else {
            $datestamp = [math]::Round((New-TimeSpan -Start (Get-Date "01/01/1970") -End (Get-Date)).TotalSeconds)
        }

        if ($image_filename) {
            $custom_args = $custom_args + ' /imagefilename "' + $image_filename + '_dfe_"' + $datestamp
            $append_attachments = $true
        }

        if ($append_attachments) {
            $custom_args = $custom_args + ' /appendattachments '
        } else {
            $custom_args = $custom_args + ' /downloadattachments '
        }
    
        $argument_list = $custom_args + ' ' + $standard_args
        
        # if org and friendly name are specified, write out what's happening 
        if ($org -And $friendly_name) {
            Write-Host "Downloading contents of $friendly_name from the $org organization"
        }
    
        Write-Host "Running dfe command with the following argument list: $argument_list"

        # run dfe
        Start-Process -FilePath $dfe_exe -ArgumentList $argument_list -NoNewWindow -Wait -Verbose -PassThru
        
        # if there are form attachments, clean everything up to land in the same folder.
        $form_images = Get-ChildItem -Path $temp_dir -File -Filter "*.pdf"

        foreach ($form in $form_images) {
            
            Write-Verbose "looking to see if there is a folder with the name $form.BaseName"

            # create folder name
            $folder = $form.DirectoryName + '\' + $form.BaseName

            if (Test-Path -Path $folder) {
                
                # move item and silently continue because the logic is built into the script and this command complains about permissions otherwise.
                Move-Item -Path $form.FullName -Destination $folder -ErrorAction SilentlyContinue

            } else {

                Write-Host "No folder with the name $folder, not moving form image."

            }
        }
        # create the csv folder in the destination if it does not exists
        if (-Not $(Test-Path -Path "$destination\dfe_csv")) {

            New-Item -Path $destination -Name "dfe_csv" -ItemType Directory -ErrorAction SilentlyContinue
        
        }

        # move csv files in the temp folder to the destination csv folder
        Get-ChildItem -Path $temp_dir -Filter "*.csv" | Move-Item -Destination "$destination\dfe_csv" -ErrorAction SilentlyContinue

        # move dfe contents to dl folder
        Get-ChildItem -Path $temp_dir -Recurse -Exclude $name | Move-Item -Destination $destination

    }

    catch { # basically anything skip to next config file
        # continue
    }

    finally {
        # stop the transcript and move over the log file.
        Stop-Transcript
        
        # if the dfe_log folder does not exist in the destination, attempt to create it, but don't try too hard
        if (-Not $(Test-Path -Path "$destination\dfe_log")) {

            New-Item -Path $destination -Name "dfe_log" -ItemType Directory -ErrorAction SilentlyContinue

        }

        # if the dfe log folder exists in the destination, copy the logs to it
        if (Test-Path -Path "$destination\dfe_log") {

            Get-ChildItem -Path "$temp_dir\dfe_log" -Recurse | Move-Item -Destination "$destination\dfe_log"

        }

        # regardless, clean up the temp dir before the next dfe run
        Remove-Item -Path "$temp_dir\*" -Recurse

        # remove all possible variables created from a config file
        Remove-Variable -Name xslt,guid,destination,image_filename,org,friendly_name,dl_status,update_status -ErrorAction SilentlyContinue

    }
}

# end logging and truncate file
Stop-Transcript

# keep top 10,000 lines of log file.
(get-content -Path $log_file)[1..100000] | Set-Content -Path $log_file -Force