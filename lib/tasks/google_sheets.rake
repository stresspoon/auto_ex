namespace :google_sheets do
  desc "Test Google Sheets service connection"
  task test_connection: :environment do
    begin
      if GoogleSheetsHelper.available?
        service = GoogleSheetsService.new
        puts "✅ Google Sheets service initialized successfully"
        
        if service.authorized?
          puts "✅ Google Sheets service is properly authorized"
        else
          puts "❌ Google Sheets service authorization failed"
        end
      else
        puts "❌ Google service account credentials not found"
        puts "📁 Expected location: config/credentials/google_service_account.json"
        puts "📖 See config/credentials/README.md for setup instructions"
      end
    rescue => e
      puts "❌ Error testing Google Sheets service: #{e.message}"
      puts "📖 See config/credentials/README.md for setup instructions"
    end
  end
  
  desc "Extract sheet ID from URL"
  task :extract_id, [:url] => :environment do |t, args|
    url = args[:url]
    if url.blank?
      puts "❌ Please provide a URL: rake google_sheets:extract_id[URL]"
      next
    end
    
    begin
      sheet_id = GoogleSheetsService.extract_sheet_id(url)
      puts "✅ Sheet ID: #{sheet_id}"
    rescue => e
      puts "❌ Error extracting sheet ID: #{e.message}"
    end
  end
  
  desc "Test reading a sheet"
  task :test_read, [:sheet_id, :range] => :environment do |t, args|
    sheet_id = args[:sheet_id]
    range = args[:range] || "Sheet1!A1:D10"
    
    if sheet_id.blank?
      puts "❌ Please provide a sheet ID: rake google_sheets:test_read[SHEET_ID,RANGE]"
      next
    end
    
    begin
      service = GoogleSheetsService.new
      data = service.read_sheet(sheet_id, range)
      
      puts "✅ Successfully read #{data.length} rows from #{range}"
      puts "📄 Data:"
      data.each_with_index do |row, index|
        puts "  Row #{index + 1}: #{row.join(', ')}"
      end
    rescue => e
      puts "❌ Error reading sheet: #{e.message}"
    end
  end
  
  desc "Test getting sheet metadata"
  task :test_metadata, [:sheet_id] => :environment do |t, args|
    sheet_id = args[:sheet_id]
    
    if sheet_id.blank?
      puts "❌ Please provide a sheet ID: rake google_sheets:test_metadata[SHEET_ID]"
      next
    end
    
    begin
      service = GoogleSheetsService.new
      metadata = service.get_sheet_metadata(sheet_id)
      
      puts "✅ Sheet Title: #{metadata[:title]}"
      puts "📄 Available sheets:"
      metadata[:sheets].each do |sheet|
        puts "  - #{sheet[:title]} (ID: #{sheet[:sheet_id]}, Index: #{sheet[:index]})"
      end
    rescue => e
      puts "❌ Error getting metadata: #{e.message}"
    end
  end
  
  desc "Test appending a row"
  task :test_append, [:sheet_id, :values] => :environment do |t, args|
    sheet_id = args[:sheet_id]
    values = args[:values]
    
    if sheet_id.blank? || values.blank?
      puts "❌ Please provide sheet ID and values: rake google_sheets:test_append[SHEET_ID,'value1,value2,value3']"
      next
    end
    
    begin
      service = GoogleSheetsService.new
      values_array = values.split(',').map(&:strip)
      
      result = service.append_row(sheet_id, values_array)
      
      if result
        puts "✅ Successfully appended row: #{values_array.join(', ')}"
      else
        puts "❌ Failed to append row"
      end
    rescue => e
      puts "❌ Error appending row: #{e.message}"
    end
  end
  
  desc "Test updating a cell"
  task :test_update, [:sheet_id, :range, :value] => :environment do |t, args|
    sheet_id = args[:sheet_id]
    range = args[:range]
    value = args[:value]
    
    if sheet_id.blank? || range.blank? || value.blank?
      puts "❌ Please provide sheet ID, range, and value: rake google_sheets:test_update[SHEET_ID,A1,VALUE]"
      next
    end
    
    begin
      service = GoogleSheetsService.new
      result = service.update_cell(sheet_id, range, value)
      
      if result
        puts "✅ Successfully updated cell #{range} with value: #{value}"
      else
        puts "❌ Failed to update cell"
      end
    rescue => e
      puts "❌ Error updating cell: #{e.message}"
    end
  end
end