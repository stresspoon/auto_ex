class BackgroundScheduler
  include Singleton
  
  def initialize
    @running = false
    @thread = nil
  end
  
  def start
    return if @running
    
    @running = true
    @thread = Thread.new do
      Rails.logger.info "BackgroundScheduler started"
      
      while @running
        begin
          # 1분마다 실행
          run_scheduled_tasks
          sleep 60
        rescue => e
          Rails.logger.error "BackgroundScheduler error: #{e.message}"
          Rails.logger.error e.backtrace.join("\n")
          sleep 60
        end
      end
    end
  end
  
  def stop
    @running = false
    @thread&.join(5)
    Rails.logger.info "BackgroundScheduler stopped"
  end
  
  def running?
    @running && @thread&.alive?
  end
  
  private
  
  def run_scheduled_tasks
    Rails.logger.info "Running scheduled tasks at #{Time.current}"
    
    # 활성 캠페인 동기화
    sync_active_campaigns
    
    # 미검증 신청자 검증
    verify_pending_applicants
    
    # 3일 지난 신청자 메일 발송
    send_scheduled_emails
  end
  
  # 수동으로 전체 재검증 실행
  def trigger_full_reverification
    Rails.logger.info "Manual full reverification triggered"
    ManualReverifyJob.new.perform
  end
  
  def sync_active_campaigns
    Campaign.active.find_each do |campaign|
      begin
        Rails.logger.info "Syncing campaign: #{campaign.name}"
        CampaignSyncJob.new.perform(campaign.id)
      rescue => e
        Rails.logger.error "Failed to sync campaign #{campaign.id}: #{e.message}"
      end
    end
  end
  
  def verify_pending_applicants
    # 미검증이면서 SNS URL이 있는 신청자
    Applicant.where(verified: false)
             .where("naver_blog_url IS NOT NULL OR instagram_url IS NOT NULL OR threads_url IS NOT NULL")
             .find_each do |applicant|
      begin
        Rails.logger.info "Verifying applicant: #{applicant.name}"
        VerifyApplicantJob.new.perform(applicant.id)
      rescue => e
        Rails.logger.error "Failed to verify applicant #{applicant.id}: #{e.message}"
      end
    end
  end
  
  def send_scheduled_emails
    # 3일 지났고 아직 메일 안 보낸 신청자
    three_days_ago = 3.days.ago
    Applicant.where(verified: true)
             .where(email_sent_at: nil)
             .where("created_at <= ?", three_days_ago)
             .find_each do |applicant|
      begin
        Rails.logger.info "Sending result email to: #{applicant.name}"
        EmailDispatcherJob.new.perform(applicant.id)
      rescue => e
        Rails.logger.error "Failed to send email to applicant #{applicant.id}: #{e.message}"
      end
    end
  end
end