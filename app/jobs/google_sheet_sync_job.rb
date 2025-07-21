class GoogleSheetSyncJob < ApplicationJob
  queue_as :default

  # Stub job to sync campaign data from Google Sheets
  def perform(campaign_id = nil)
    Rails.logger.info '[GoogleSheetSyncJob] Executing stub sync'
    CampaignSyncJob.new.perform(campaign_id)
  end
end
