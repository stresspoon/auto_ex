# Google API Configuration
# This initializer sets up the Google API client for the application

# Only configure if Google API is available
begin
  require 'google/apis'
  require 'google/apis/sheets_v4'
  
  # Set up Google API client defaults
  Google::Apis::ClientOptions.default.application_name = "Experiencer Selector"
  Google::Apis::ClientOptions.default.application_version = "1.0.0"

  # Configure request options
  Google::Apis::RequestOptions.default.retries = 3
  # Note: timeout_sec might not be available in newer versions

  # Set up logging for Google API requests (optional, useful for debugging)
  if Rails.env.development?
    Google::Apis.logger = Rails.logger
    Google::Apis.logger.level = Logger::DEBUG
  end
rescue LoadError => e
  Rails.logger.warn "Google API client not available: #{e.message}"
end

# Preload the Google Sheets service to catch configuration errors early
Rails.application.config.after_initialize do
  begin
    # Only initialize if credentials exist
    credentials_path = ENV.fetch('GOOGLE_SERVICE_ACCOUNT_PATH', 'config/credentials/google_service_account.json')
    full_path = Rails.root.join(credentials_path)
    
    if File.exist?(full_path)
      google_sheets_service = GoogleSheetsService.new
      Rails.logger.info "Google Sheets service initialized successfully"
      
      # Optional: Test authorization
      if google_sheets_service.authorized?
        Rails.logger.info "Google Sheets service is properly authorized"
      else
        Rails.logger.warn "Google Sheets service authorization may be invalid"
      end
    else
      Rails.logger.warn "Google service account credentials not found at #{full_path}"
      Rails.logger.warn "Google Sheets functionality will not be available"
    end
  rescue => e
    Rails.logger.error "Failed to initialize Google Sheets service: #{e.message}"
    Rails.logger.error "Google Sheets functionality will not be available"
  end
end

# Add helper methods to access Google Sheets service
Rails.application.config.after_initialize do
  ApplicationController.class_eval do
    protected
    
    def google_sheets_service
      @google_sheets_service ||= GoogleSheetsService.new
    end
    
    def google_sheets_available?
      credentials_path = Rails.root.join('config', 'credentials', 'google_service_account.json')
      File.exist?(credentials_path)
    end
  end
end

# Add global helper method
module GoogleSheetsHelper
  def self.service
    @service ||= GoogleSheetsService.new
  end
  
  def self.available?
    credentials_path = Rails.root.join('config', 'credentials', 'google_service_account.json')
    File.exist?(credentials_path)
  end
end