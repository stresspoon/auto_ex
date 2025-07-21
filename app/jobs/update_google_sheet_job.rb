class UpdateGoogleSheetJob < ApplicationJob
  queue_as :default

  # Stub job to update data to Google Sheets
  def perform(*args)
    Rails.logger.info '[UpdateGoogleSheetJob] Stub update executed'
  end
end
