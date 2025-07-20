# 1. 데이터 동기화 담당 Job
class CampaignSyncJob < ApplicationJob
  queue_as :default

  def perform(campaign_id = nil)
    if campaign_id
      campaign = Campaign.find_by(id: campaign_id)
      sync_campaign(campaign) if campaign
    else
      # 모든 활성 캠페인 동기화
      Campaign.where(active: true).find_each do |campaign|
        sync_campaign(campaign)
      end
    end
  end

  private

  def sync_campaign(campaign)
    Rails.logger.info "[CampaignSyncJob] Syncing campaign: #{campaign.name}"
    settings = campaign.cached_settings
    return unless settings[:sheet_id]

    service = GoogleSheetsService.new
    sheet_name = service.get_sheet_metadata(settings[:sheet_id])[:sheets].first[:title]
    range = "#{sheet_name}!A2:J"
    rows = service.read_sheet(settings[:sheet_id], range)

    rows.each_with_index do |row, index|
      # 구글 시트의 실제 컬럼 구조에 맞게 수정
      # 안전한 값 추출을 위해 nil 체크 추가
      email = row[3].to_s.strip  # D열로 변경 (이메일이 실제로 있는 위치)
      next if email.blank? || !email.include?('@')

      applicant = campaign.applicants.find_or_initialize_by(email: email)

      # Update attributes from sheet with safe access - 존재하는 컬럼만 업데이트
      applicant.submitted_at = parse_korean_time(row[0].to_s) rescue Time.current
      applicant.name = row[1].to_s.strip  # B열: 이름
      # applicant.sns_id = row[2].to_s.strip  # 컬럼이 없으므로 주석 처리
      applicant.phone = row[2].to_s.strip  # C열: 전화번호 (phone 컬럼 사용)
      # applicant.info_agreement = (row[5].to_s.strip.upcase == 'TRUE' || row[5] == true)  # 컬럼이 없으므로 주석 처리
      applicant.row_number = index + 2  # row_number 컬럼 사용

      # ---- START: Verification Status Update Logic ----
      # J열(인덱스 9)에서 선정 여부 확인 - 체크박스 값
      verification_status = row[9]
      
      Rails.logger.info "[CampaignSyncJob] #{applicant.email}: J열 선정여부 = #{verification_status.inspect}"
      
      # 이전 상태 저장 (상태 변경 감지용)
      previous_status = applicant.status
      
      # 체크박스 상태에 따라 지원자 상태 업데이트 (기존 상태에 관계없이)
      if verification_status == true
        # 체크박스가 체크된 경우 → 선정
        applicant.status = 'selected'
        applicant.verified_at = Time.current
        Rails.logger.info "[CampaignSyncJob] ✅ 선정 처리: #{applicant.email}"
      elsif verification_status == false || verification_status.nil?
        # 체크박스가 체크 안된 경우 또는 값이 없는 경우 → 미선정
        applicant.status = 'rejected'  
        applicant.verified_at = Time.current
        Rails.logger.info "[CampaignSyncJob] ❌ 미선정 처리: #{applicant.email}"
      end
      
      # 상태가 변경되었고 선정으로 바뀐 경우 이메일 발송 기록 초기화
      if previous_status != applicant.status && applicant.selected?
        Rails.logger.info "[CampaignSyncJob] 🔄 상태 변경 감지: #{previous_status} → #{applicant.status}"
        
        # 선정으로 바뀐 경우 이메일 재발송을 위해 발송 기록 초기화
        if applicant.email_sent_at.present?
          Rails.logger.info "[CampaignSyncJob] 📧 이메일 재발송을 위해 발송 기록 초기화: #{applicant.email}"
          applicant.email_sent_at = nil
        end
      end
      # ---- END: Verification Status Update Logic ----

      if applicant.changed?
        Rails.logger.info "[CampaignSyncJob] Updating applicant: #{applicant.email}, Status: #{applicant.status}"
        
        # 새로운 지원자인 경우 J열에 체크박스 삽입
        is_new_applicant = applicant.new_record?
        
        applicant.save!
        
        # 새로운 지원자에게 J열 체크박스 자동 삽입
        if is_new_applicant
          Rails.logger.info "[CampaignSyncJob] 새로운 지원자 감지, J열에 체크박스 삽입: #{applicant.name}"
          insert_checkbox_for_applicant(applicant, settings[:sheet_id], sheet_name)
        end
      end
      
      # 선정 상태로 변경된 지원자에게 즉시 메일 발송
      if applicant.selected? && applicant.email_sent_at.nil?
        Rails.logger.info "[CampaignSyncJob] 📧 선정자 즉시 메일 발송: #{applicant.name}"
        begin
          EmailDispatcherJob.new.perform(applicant.id)
        rescue => e
          Rails.logger.error "[CampaignSyncJob] 메일 발송 실패: #{applicant.name} - #{e.message}"
        end
      end
    end
    Rails.logger.info "[CampaignSyncJob] Finished syncing #{rows.count} applicants for #{campaign.name}."
  rescue => e
    Rails.logger.error "[CampaignSyncJob] FAILED to sync campaign: #{campaign.name}. Reason: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
  end

  def parse_korean_time(time_str)
    return Time.current unless time_str.is_a?(String)

    # '오전/오후'를 'AM/PM'으로 변경
    time_str_en = time_str.sub('오후', 'PM').sub('오전', 'AM')
    
    # 한 자리 숫자도 인식할 수 있도록 유연한 포맷으로 수정 ('%m' -> '%-m' 등)
    DateTime.strptime(time_str_en, '%Y. %-m. %-d %p %-l:%M:%S').in_time_zone
  rescue ArgumentError
    # 파싱 실패 시 현재 시간으로 대체
    Time.current
  end
  
  # 새로운 지원자의 J열에 체크박스 삽입
  def insert_checkbox_for_applicant(applicant, sheet_id, sheet_name)
    begin
      service = GoogleSheetsService.new
      
      # 지원자의 행 번호로 J열에 체크박스 삽입
      row_number = applicant.row_number
      
      if row_number && row_number > 1
        success = service.insert_checkbox_in_j_column(sheet_id, row_number, sheet_name)
        
        if success
          Rails.logger.info "[CampaignSyncJob] ✅ J#{row_number} 셀에 체크박스 삽입 완료: #{applicant.name}"
        else
          Rails.logger.warn "[CampaignSyncJob] ⚠️ J#{row_number} 셀 체크박스 삽입 실패: #{applicant.name}"
        end
      else
        Rails.logger.warn "[CampaignSyncJob] ⚠️ 유효하지 않은 행 번호: #{applicant.name} (row: #{row_number})"
      end
      
    rescue => e
      Rails.logger.error "[CampaignSyncJob] ❌ 체크박스 삽입 중 오류: #{applicant.name} - #{e.message}"
    end
  end
end 