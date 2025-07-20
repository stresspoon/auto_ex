# BackgroundScheduler 자동 시작 설정
Rails.application.config.after_initialize do
  if Rails.env.development? || Rails.env.production?
    begin
      Rails.logger.info "Starting BackgroundScheduler..."
      BackgroundScheduler.instance.start
      Rails.logger.info "BackgroundScheduler started successfully"
    rescue => e
      Rails.logger.error "Failed to start BackgroundScheduler: #{e.message}"
    end
  end
end