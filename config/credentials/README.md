# Google Service Account Setup

## 1. Create a Google Cloud Project
1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select an existing one
3. Enable the Google Sheets API

## 2. Create Service Account
1. Go to "IAM & Admin" → "Service Accounts"
2. Click "Create Service Account"
3. Fill in the details:
   - **Service Account Name**: experiencer-selector
   - **Description**: Service account for Experiencer Selector app
4. Click "Create and Continue"

## 3. Grant Permissions (Optional)
- For basic usage, no additional roles are needed
- The service account will only access sheets that are explicitly shared with it

## 4. Create and Download Key
1. Click on the created service account
2. Go to "Keys" tab
3. Click "Add Key" → "Create new key"
4. Select "JSON" format
5. Click "Create" - this will download the JSON file

## 5. Setup in Rails App
1. Rename the downloaded JSON file to `google_service_account.json`
2. Place it in `config/credentials/google_service_account.json`
3. **Important**: This file contains sensitive information - never commit it to version control

## 6. Share Google Sheets
For each Google Sheet you want to access:
1. Open the Google Sheet
2. Click "Share" button
3. Add the service account email (found in the JSON file as `client_email`)
4. Give it "Editor" permissions
5. Click "Send"

## 7. Environment Variables (Optional)
Instead of using a JSON file, you can set environment variables:
```bash
export GOOGLE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
export GOOGLE_CLIENT_EMAIL="your-service-account@your-project-id.iam.gserviceaccount.com"
export GOOGLE_PROJECT_ID="your-project-id"
```

## Security Notes
- Never commit the `google_service_account.json` file to version control
- The `.gitignore` file should include `config/credentials/google_service_account.json`
- Consider using environment variables in production
- Regularly rotate service account keys

## Testing
After setup, you can test the connection using the Rails console:
```ruby
# Test the service
service = GoogleSheetsService.new
puts service.authorized?

# Test reading a sheet (replace with your sheet ID)
sheet_id = "your-sheet-id"
data = service.read_sheet(sheet_id, "Sheet1!A1:D10")
puts data
```