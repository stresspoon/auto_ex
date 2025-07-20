// app/javascript/controllers/campaign_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["statValue", "card"]
  
  connect() {
    // 5초마다 통계 업데이트
    this.refreshStats()
    this.statsInterval = setInterval(() => {
      this.refreshStats()
    }, 5000)
  }
  
  disconnect() {
    if (this.statsInterval) {
      clearInterval(this.statsInterval)
    }
  }
  
  async refreshStats() {
    try {
      const response = await fetch('/api/v1/campaigns', {
        headers: {
          'Accept': 'application/json',
          'X-CSRF-Token': document.querySelector('[name="csrf-token"]').content
        }
      })
      
      if (response.ok) {
        const data = await response.json()
        this.updateStats(data)
      }
    } catch (error) {
      console.error('Failed to refresh stats:', error)
    }
  }
  
  updateStats(data) {
    // 통계 업데이트
    if (data.today_applicants !== undefined) {
      const todayElement = document.querySelector('[data-stat="today-applicants"]')
      if (todayElement) {
        todayElement.textContent = `${data.today_applicants}명`
        this.animateValue(todayElement)
      }
    }
    
    if (data.selection_rate !== undefined) {
      const rateElement = document.querySelector('[data-stat="selection-rate"]')
      if (rateElement) {
        rateElement.textContent = `${data.selection_rate}%`
      }
    }
    
    if (data.active_campaigns !== undefined) {
      const activeElement = document.querySelector('[data-stat="active-campaigns"]')
      if (activeElement) {
        activeElement.textContent = `${data.active_campaigns}개`
      }
    }
  }
  
  animateValue(element) {
    element.classList.add('loading')
    setTimeout(() => {
      element.classList.remove('loading')
    }, 1500)
  }
}

// app/javascript/controllers/auto_refresh_controller.js
import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  static values = { url: String, interval: Number }
  
  connect() {
    if (this.hasUrlValue) {
      this.startRefreshing()
    }
  }
  
  disconnect() {
    this.stopRefreshing()
  }
  
  startRefreshing() {
    this.refreshTimer = setInterval(() => {
      this.refresh()
    }, this.intervalValue || 60000) // 기본값 1분
  }
  
  stopRefreshing() {
    if (this.refreshTimer) {
      clearInterval(this.refreshTimer)
    }
  }
  
  async refresh() {
    const frame = this.element.closest('turbo-frame')
    if (frame) {
      await Turbo.visit(this.urlValue, { frame: frame.id })
    }
  }
}

// app/javascript/controllers/index.js
import { application } from "./application"
import CampaignController from "./campaign_controller"
import AutoRefreshController from "./auto_refresh_controller"

application.register("campaign", CampaignController)
application.register("auto-refresh", AutoRefreshController)

// app/jobs/google_sheet_sync_job.rb (백그라운드 작업)
class GoogleSheetSyncJob < ApplicationJob
  queue_as :default
  
  def perform(campaign_id)
    campaign = Campaign.find(campaign_id)
    return unless campaign.active?
    
    # Google Sheets API를 사용한 데이터 동기화
    sheet_service = GoogleSheetsService.new(campaign.google_sheet_url)
    new_applicants = sheet_service.fetch_new_applicants(campaign.last_synced_at)
    
    new_applicants.each do |applicant_data|
      applicant = campaign.applicants.find_or_initialize_by(email: applicant_data[:email])
      
      applicant.update!(
        name: applicant_data[:name],
        phone: applicant_data[:phone],
        naver_blog_url: applicant_data[:naver_blog_url],
        instagram_url: applicant_data[:instagram_url],
        threads_url: applicant_data[:threads_url]
      )
      
      # SNS 검증 작업 큐에 추가
      VerifySnsJob.perform_later(applicant)
    end
    
    campaign.update(last_synced_at: Time.current)
    
    # 다음 동기화 스케줄링 (1분 후)
    GoogleSheetSyncJob.set(wait: 1.minute).perform_later(campaign_id)
  end
end

// app/jobs/verify_sns_job.rb
class VerifySnsJob < ApplicationJob
  queue_as :default
  
  def perform(applicant)
    applicant.verify!
    
    # 결과를 구글 시트에 업데이트
    UpdateGoogleSheetJob.perform_later(applicant)
  end
end

// app/jobs/send_result_email_job.rb
class SendResultEmailJob < ApplicationJob
  queue_as :default
  
  def perform(applicant)
    if applicant.selected?
      CampaignMailer.selection_email(applicant).deliver_later
    else
      CampaignMailer.rejection_email(applicant).deliver_later
    end
    
    applicant.update(email_sent_at: Time.current)
  end
end