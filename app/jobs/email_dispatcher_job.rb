# 2. 이메일 발송 담당 Job
class EmailDispatcherJob < ApplicationJob
  queue_as :default

  def perform(applicant_id = nil)
    Rails.logger.info "[EmailDispatcherJob] Starting to dispatch emails."
    
    if applicant_id
      # 특정 지원자에게 메일 발송
      applicant = Applicant.find(applicant_id)
      send_email_to_applicant(applicant)
    else
      # 메일 미발송 지원자를 일괄 처리
      applicants_to_process = Applicant.where(email_sent_at: nil)
                                       .where(verified: true)
      
      Rails.logger.info "[EmailDispatcherJob] Found #{applicants_to_process.count} applicants to process"
      
      applicants_to_process.each do |applicant|
        send_email_to_applicant(applicant)
      end
    end
    
    Rails.logger.info "[EmailDispatcherJob] Finished."
  end

  private

  def send_email_to_applicant(applicant)
    campaign = applicant.campaign
    
    begin
      Rails.logger.info "[EmailDispatcherJob] Sending email to: #{applicant.name} (#{applicant.email})"
      
      # 개발 환경에서는 테스트 모드, 프로덕션에서는 캠페인별 SMTP 설정 적용
      if Rails.env.development?
        Rails.application.config.action_mailer.delivery_method = :test
      elsif campaign.sender_email.present? && campaign.sender_password.present?
        configure_smtp_for_campaign(campaign)
      end
      
      if applicant.selected?
        # 선정 메일 발송
        ApplicantMailer.with(applicant: applicant).selection_email.deliver_now
        Rails.logger.info "[EmailDispatcherJob] ✅ Selection email sent to #{applicant.name}"
      else
        # 미선정 메일 발송
        ApplicantMailer.with(applicant: applicant).rejection_email.deliver_now
        Rails.logger.info "[EmailDispatcherJob] ✅ Rejection email sent to #{applicant.name}"
      end
      
      # DB에 발송 완료 기록
      applicant.update!(email_sent_at: Time.current)
      
      # 구글 시트 K열에 기록
      update_google_sheet(applicant, campaign)
      
    rescue => e
      Rails.logger.error "[EmailDispatcherJob] ❌ Failed to send email to #{applicant.name}: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
    end
  end

  def configure_smtp_for_campaign(campaign)
    # 캠페인별 SMTP 설정
    ActionMailer::Base.smtp_settings = {
      address: 'smtp.gmail.com',
      port: 587,
      domain: 'gmail.com',
      user_name: campaign.sender_email,
      password: campaign.sender_password,
      authentication: 'plain',
      enable_starttls_auto: true
    }
    
    Rails.logger.info "[EmailDispatcherJob] SMTP configured for #{campaign.sender_email}"
  end

  def update_google_sheet(applicant, campaign)
    return unless campaign.sheet_id

    begin
      service = GoogleSheetsService.new
      sheet_name = service.get_sheet_metadata(campaign.sheet_id)[:sheets].first[:title]
      
      # 이메일로 행 번호 찾기
      range = "#{sheet_name}!A2:D"
      rows = service.read_sheet(campaign.sheet_id, range)
      
      row_index = nil
      rows.each_with_index do |row, idx|
        if row[3] == applicant.email # D열이 이메일
          row_index = idx + 2 # 0-based index + header row
          break
        end
      end
      
      if row_index
        # K열에 "SENT" 기록
        service.write_to_cell(campaign.sheet_id, "#{sheet_name}!K#{row_index}", "SENT")
        Rails.logger.info "[EmailDispatcherJob] ✅ Updated Google Sheet row #{row_index} for #{applicant.name}"
      else
        Rails.logger.warn "[EmailDispatcherJob] ⚠️ Could not find row for #{applicant.email} in Google Sheet"
      end
      
    rescue => e
      Rails.logger.error "[EmailDispatcherJob] ❌ Failed to update Google Sheet for applicant #{applicant.id}: #{e.message}"
    end
  end
end 