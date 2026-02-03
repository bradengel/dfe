# DFE Centralization Script

This script iterates through config files to download NextGen Dynamic Forms form submissions based on the requirements of the users that requst that form submissions be downloaded to a network share folder on \\\NETWORK_PATH

## Requirements
- PowerShell 5.1
    - [ConfigFile module: ](https://github.com/alekdavis/ConfigFile) ```Install-Module -Name ConfigFile```
        - Configuration files must be formatted in JSON.  This is to ensure that they will be easily parseable by other languages.
- DFE application from Next Gen knowledge base
    - The DFE application must be configured with a user

# Usage
## dfe.ps1 usage
1. Copy the default_conf.json and get the xslt file that specifies the fields to capture from the user
2. Rename the files to something that makes sense for the form that is being downloaded
3. Change the contents of the config file to reflect what the user wants
4. Ensure that the configurion file has the ".conf" extension
5. Test the configuration with the ```-Test``` switch
6. Move configuration file and into conf directory
7. The scheduled dfe job the server will automatically include the new configuration files

## Testing Configuration Files
*If you wish to test DFE on a computer other than the DFE server, clone the repository to the computer that you want to test from.*
1. Create the xslt and json conf file for the dfe.ps1 script and DFE program
    - Ensure that you have specified the ```xslt``` and ```destination``` parameters according to where the xslt file exists and where test documents should be downloaded
2. On a computer with DFE installed, run the dfe.ps1 script with the ```test``` switch
3. Specify the DFE executable location with the ```-exe``` switch
4. Specify the location of the configuration file with the ```-config``` switch
5. Continue with running the script

### Notes on Testing dfe.ps1
- Testing inserts the ```/bypassdataupdate``` ```/bypassimageupdate``` which enables dfe to download the same forms mulitple times
- If the configuration file specifies values for ```update_status```, forms will be moved to the specified status.  For continued testing, manually move the form submissions back to the desired beginning status before each test run

## Components

### dfe.ps1
This script wraps the dfe executable and adds functionality for scheduling, logging, and consolidation of downloaded form submission attachments.  Specifially it:
- Iterates through the configuration files present in the ./conf folder
- Creates a DFE command based on the content of the configuration file
- Executes the DFE command to download the form submissions specified by the configuration file
- Cleans up the downloaded files
    -If there are form attachments [uploaded documents], a folder gets created by DFE for those files, but the form image gets put in the parent folder.  The script moves the image into the corresponding folder
- Moves the downloaded and cleaned form submission data to the configured "destination" folder
#### Notes
- The DFE executable path is hard coded in the script with the variable ```$dfe_exe```.  Change this to the path of your DFE executable or configure the scheduled task to use the ```-dfe_exe``` switch and pass the DFE executable path in double quotes.
- The Next Gen DFE program generates a csv of the form submission data.  These files are moved into a dfe_csv folder in the destination
- The dfe.ps1 script creates a log file of each DFE download it does and stores that in a dfe_log folder in the destination
- The dfe.ps1 also creates a global log file in the same directory as the script.  This file does not include information regarding the actual DFE download process.


### default_conf.json
- This file provides the configuration options that can be specified by the user who requests downloaded form submissions.
- To use the file:
    1. Copy the file and open it in a text editor
    2. Fill in the required parameters and whichever optional parameters you wish
    3. Rename the file to end in *.conf. (It currently has the .json file extension so that text editors that care about file extensions will format the file with json coloring, making editing easier).
    4. Move the file (along with it's xslt) to the conf directory
    5. Use git to update the production repository

## Configurable Parameters
The parameters correspond to the DFE command switches deemed valuable enough to include as options for those wishing to use a centralized DFE process.

### Required Parameters

#### xslt

- The xslt is a xml file that defines the fields that are to be downloaded to the "dl" folder
- The xslt must be in the ./conf folder
- corresponds with the ```/ss``` or ```/iss``` DFE switch

#### guid
- This is the identifier of the form to be downloaded.  Get it from the NextGen Dynamic Forms form editior of the form that you need to download
- It looks like this ```XXXXXXX-XXX-XXXX-XXXX-XXXXXXXXXXXX```
- corresponds with the ```/f``` or ```/i``` DFE switch

#### 'org' and 'friendly_name'
- These are just so we can locate the form in question easily

#### destination
- This is the **FULL** path where the contents of the DFE download should be moved to
- Example: ```\\\\NETWORK_PATH```
    - Extra slashes are json escape characters and required for both UNC paths and local paths

### Optional Parameters

#### image_filename
*If the form that you are downloading has form attachments, renmaing form submission images will break the default functionality of the dfe.ps1 script to move form submission images into folders with the corresponding form attachments folder*
- Use this parameter to define the filename of the pdf of the downloaded file
- Custom values will be *appended* with "_dfe_dateTimeStamp.pdf* like: "dfe_yyyyMMdd_HHmm.pdf"
- Defaults to the unique ID of the form submission (long alphanumeric string)
- Use the filed name(s) that you wish to name the form submission image file
- Reserved variables can be used as well.  For information on reserved variables, log into Dynamic Forms and navigate to the folloing link: [https://nextgenweb.screenstepslive.com/s/16772/m/64464/l/677587-other-reserved-field-names-for-xslt-files](https://nextgenweb.screenstepslive.com/s/16772/m/64464/l/677587-other-reserved-field-names-for-xslt-files)
- Example:
    - Form name in Dynamic Forms: test form
    - Form fileds used for image file naming: first_name, last_name
    - Desired image name: <last_name>_<first_name>.pdf
    - image_filename value in configuration file: "{last_name}_{first_name}"
    - Resulting image filename: dfe_<last_name>_<first_name>_yyyyMMdd_HHmm.pdf
    - A form where the participant has a first name of "George", last name "Washington", downloaded at 2:05 pm on October 29, 2020 would have the name: "dfe_Washington_George_20201029_1405.pdf```

#### dl_status
- Comma separated list of statuses to download with DFE.  If blank all completed form submissions that have not been downloaded by DFE will be downloaded
- 0 = Pending, 1 = Processed, 3 = Multi Pending, 4 = Payment Pending, 5 = Draft, 6 = Rejected, 88888 = Deleted, 99999 = Archived
- Corresponds with the ```/statuses``` switch

#### update_status
- Specifies the status that downloaded forms will be updated to when DFE is used to download the form submission. Single number.
- Corresponds with the ```/updatedformstatusvalue``` DFE switch
- See status numbers for dl_status

## Unconfigurable (hardcoded) switches
*See DFE Command KB article on these switches for details*
* ```/downloadattachments```
* ```/color```
* ```/uniqueattachmentfilenames```
* ```/donotresizeimageattachments```
* ```/donotresizepdfattachments```
* ```/datafilename "dfe_{date:yyyyMMdd_HHmm}.csv"```
* ```/silent```
