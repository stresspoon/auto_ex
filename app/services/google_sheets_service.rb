require 'google/apis/sheets_v4'
require 'googleauth'

class GoogleSheetsService
  include Google::Apis::SheetsV4
  
  attr_reader :service
  
  def initialize
    @service = Google::Apis::SheetsV4::SheetsService.new
    @service.authorization = authorize
  end
  
  # Read data from a sheet
  # @param sheet_id [String] The Google Sheet ID
  # @param range [String] The range in A1 notation (e.g., 'Sheet1!A1:D10')
  # @return [Array] Array of rows, each row is an array of values
  def read_sheet(sheet_id, range)
    # value_render_option을 추가하여 서식 없는 원시 값(true/false 불리언)을 받도록 수정
    response = @service.get_spreadsheet_values(sheet_id, range, value_render_option: 'UNFORMATTED_VALUE')
    response.values || []
  end
  
  # Update a single cell or range
  # @param sheet_id [String] The Google Sheet ID
  # @param range [String] The range in A1 notation (e.g., 'Sheet1!A1')
  # @param value [String, Array] The value(s) to update
  # @return [Boolean] Success status
  def update_cell(sheet_id, range, value)
    begin
      # Convert single value to array format expected by API
      values = value.is_a?(Array) ? value : [[value]]
      
      value_range = Google::Apis::SheetsV4::ValueRange.new(
        range: range,
        values: values
      )
      
      @service.update_spreadsheet_value(
        sheet_id,
        range,
        value_range,
        value_input_option: 'RAW'
      )
      
      Rails.logger.info "Successfully updated cell #{range} in sheet #{sheet_id}"
      true
    rescue Google::Apis::Error => e
      Rails.logger.error "Google Sheets API Error: #{e.message}"
      raise StandardError, "Failed to update cell: #{e.message}"
    end
  end
  
  # Append a row to the sheet
  # @param sheet_id [String] The Google Sheet ID
  # @param values [Array] Array of values to append as a new row
  # @param sheet_name [String] The name of the sheet tab (default: 'Sheet1')
  # @return [Boolean] Success status
  def append_row(sheet_id, values, sheet_name = 'Sheet1')
    begin
      range = "#{sheet_name}!A:Z"  # Use full range to let API determine where to append
      
      value_range = Google::Apis::SheetsV4::ValueRange.new(
        range: range,
        values: [values]
      )
      
      @service.append_spreadsheet_value(
        sheet_id,
        range,
        value_range,
        value_input_option: 'RAW'
      )
      
      Rails.logger.info "Successfully appended row to sheet #{sheet_id}"
      true
    rescue Google::Apis::Error => e
      Rails.logger.error "Google Sheets API Error: #{e.message}"
      raise StandardError, "Failed to append row: #{e.message}"
    end
  end
  
  # Get sheet metadata (useful for getting sheet names, etc.)
  # @param sheet_id [String] The Google Sheet ID
  # @return [Hash] Sheet metadata
  def get_sheet_metadata(sheet_id)
    begin
      response = @service.get_spreadsheet(sheet_id)
      {
        title: response.properties.title,
        sheets: response.sheets.map do |sheet|
          {
            title: sheet.properties.title,
            sheet_id: sheet.properties.sheet_id,
            index: sheet.properties.index
          }
        end
      }
    rescue Google::Apis::Error => e
      Rails.logger.error "Google Sheets API Error: #{e.message}"
      raise StandardError, "Failed to get sheet metadata: #{e.message}"
    end
  end

  def write_to_cell(sheet_id, range, value)
    value_range = Google::Apis::SheetsV4::ValueRange.new(values: [[value]])
    @service.update_spreadsheet_value(sheet_id, range, value_range, value_input_option: 'USER_ENTERED')
  end

  # Clear values in a range
  # @param sheet_id [String] The Google Sheet ID
  # @param range [String] The range to clear
  def clear_values(sheet_id, range, clear_body)
    @service.clear_values(sheet_id, range, clear_body)
  end
  
  # J열에 체크박스 삽입 (신규 행에 대해)
  # @param sheet_id [String] The Google Sheet ID  
  # @param row_number [Integer] 행 번호 (1-based)
  # @param sheet_name [String] 시트 이름 (기본: 첫 번째 시트)
  def insert_checkbox_in_j_column(sheet_id, row_number, sheet_name = nil)
    begin
      # 시트 이름이 없으면 첫 번째 시트 이름 가져오기
      if sheet_name.nil?
        sheet_metadata = get_sheet_metadata(sheet_id)
        sheet_name = sheet_metadata[:sheets].first[:title]
      end
      
      # J열의 특정 행에 체크박스 설정
      range = "#{sheet_name}!J#{row_number}"
      
      Rails.logger.info "J#{row_number} 셀에 체크박스 삽입 시도..."
      
      # 먼저 해당 셀에 FALSE 값 설정 (체크되지 않은 상태)
      update_cell(sheet_id, range, false)
      
      # 그 다음 해당 셀에 체크박스 데이터 검증 규칙 적용
      sheet_id_number = get_sheet_id_by_name(sheet_id, sheet_name)
      
      requests = [{
        set_data_validation: {
          range: {
            sheet_id: sheet_id_number,
            start_row_index: row_number - 1,
            end_row_index: row_number,
            start_column_index: 9, # J열 (0-based, J = 9)
            end_column_index: 10
          },
          rule: {
            condition: {
              type: 'BOOLEAN'
            },
            show_custom_ui: true,
            strict: true
          }
        }
      }]
      
      batch_update_request = Google::Apis::SheetsV4::BatchUpdateSpreadsheetRequest.new(
        requests: requests
      )
      
      @service.batch_update_spreadsheet(sheet_id, batch_update_request)
      
      Rails.logger.info "✅ J#{row_number} 셀에 체크박스 삽입 완료"
      true
      
    rescue Google::Apis::Error => e
      Rails.logger.error "체크박스 삽입 실패: #{e.message}"
      false
    rescue => e
      Rails.logger.error "체크박스 삽입 중 오류: #{e.message}"
      false
    end
  end
  
  # 시트 이름으로 시트 ID 가져오기
  def get_sheet_id_by_name(spreadsheet_id, sheet_name)
    sheet_metadata = get_sheet_metadata(spreadsheet_id)
    sheet = sheet_metadata[:sheets].find { |s| s[:title] == sheet_name }
    sheet ? sheet[:sheet_id] : 0
  end
  
  # Extract sheet ID from Google Sheets URL
  # @param url [String] The Google Sheets URL
  # @return [String] The sheet ID
  def self.extract_sheet_id(url)
    return url if url.match?(/^[a-zA-Z0-9\-_]+$/)
    
    # Extract from various URL formats
    patterns = [
      %r{/spreadsheets/d/([a-zA-Z0-9\-_]+)},
      %r{/d/([a-zA-Z0-9\-_]+)},
      %r{key=([a-zA-Z0-9\-_]+)},
      %r{id=([a-zA-Z0-9\-_]+)}
    ]
    
    patterns.each do |pattern|
      match = url.match(pattern)
      return match[1] if match
    end
    
    raise ArgumentError, "Could not extract sheet ID from URL: #{url}"
  end
  
  # Check if the service has proper authorization
  # @return [Boolean] Authorization status
  def authorized?
    begin
      # Try to make a simple request to test authorization
      @service.get_spreadsheet('test')
      true
    rescue Google::Apis::AuthorizationError
      false
    rescue => e
      # Other errors might indicate authorization is working but sheet doesn't exist
      true
    end
  end
  
  private
  
  # Authorize the service account
  # @return [Google::Auth::ServiceAccountCredentials] Authorized credentials
  def authorize
    credentials_path = ENV.fetch('GOOGLE_SERVICE_ACCOUNT_PATH', 'config/credentials/google_service_account.json')
    full_path = Rails.root.join(credentials_path)
    
    unless File.exist?(full_path)
      raise StandardError, "Google service account credentials not found at #{full_path}"
    end
    
    begin
      Google::Auth::ServiceAccountCredentials.make_creds(
        json_key_io: File.open(full_path),
        scope: Google::Apis::SheetsV4::AUTH_SPREADSHEETS
      )
    rescue => e
      Rails.logger.error "Failed to authorize Google Sheets service: #{e.message}"
      raise StandardError, "Failed to authorize Google Sheets service: #{e.message}"
    end
  end
end