class Campaign < ApplicationRecord
  has_many :applicants, dependent: :destroy
  
  validates :name, presence: true
  validates :sheet_url, presence: true
  
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  
  def applicants_count
    applicants.count
  end
  
  def selected_count
    applicants.where(status: 'selected').count
  end
  
  def selection_rate
    return 0 if applicants_count == 0
    (selected_count.to_f / applicants_count * 100).round(1)
  end
  
  def status_badge_class
    if active?
      "bg-green-100 text-green-800"
    else
      "bg-red-100 text-red-800"
    end
  end
  
  def start_sync!
    return unless active?
    
    # BackgroundScheduler가 자동으로 1분마다 동기화
    Rails.logger.info "Campaign '#{name}' sync activated - will sync every minute"
    update(last_synced_at: Time.current, sync_status: 'syncing')
  end
  
  def stop_sync!
    update(active: false)
  end
  
  def sync_status
    return 'inactive' unless active?
    
    if last_synced_at.nil?
      'never_synced'
    elsif last_synced_at < 5.minutes.ago
      'sync_delayed'
    else
      'syncing'
    end
  end

  has_rich_text :description
  has_rich_text :email_template

  before_save :extract_sheet_id_from_url
  after_commit :flush_cache, on: [:create, :update, :destroy]

  def cached_settings
    Rails.cache.fetch("campaign-#{id}-settings", expires_in: 1.hour) do
      {
        sheet_id: sheet_id,
        instagram_check: instagram_check,
        threads_check: threads_check,
        naver_blog_check: naver_blog_check,
        instagram_followers_threshold: instagram_followers_threshold,
        threads_followers_threshold: threads_followers_threshold,
        naver_blog_followers_threshold: naver_blog_followers_threshold
      }
    end
  end

  private

  def extract_sheet_id_from_url
    return unless sheet_url.present?
    # 정규식을 사용하여 URL에서 시트 ID 추출
    match = sheet_url.match(%r{/spreadsheets/d/([a-zA-Z0-9_-]+)})
    self.sheet_id = match[1] if match
  end

  def flush_cache
    Rails.cache.delete("campaign-#{id}-settings")
  end
end
