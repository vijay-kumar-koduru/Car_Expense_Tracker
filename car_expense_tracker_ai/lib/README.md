# CarLog

## Get the APK (no installs)
1. Create a private GitHub repository.
2. Upload this folder's contents, including `.github/workflows/apk.yml`.
3. Open Actions > Build APK > Run workflow.
4. Download `carlog-apk`, unzip, and install on your phone.

## Or build on a computer
    flutter create --platforms=android --project-name carlog .
    flutter build apk --release

## Backup
The backup icon saves a CSV; choose Google Drive or phone storage. Restore replaces all entries.
Back up before installing a new build: a differently signed APK needs the old app uninstalled, which erases its data.

## CSV format
type,date,amount,note,odo,price,tolls,due (dates as YYYY-MM-DD)
