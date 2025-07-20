require 'table_print'

namespace :check_applicants do
  desc "Checks applicants from Google Sheets for a given campaign and reports who will receive emails."
  task report: :environment do
    campaign = Campaign.first
    unless campaign
      puts "캠페인을 찾을 수 없습니다."
      next
    end

    sheet_id = campaign.sheet_id
    unless sheet_id
      puts "유효한 구글 시트가 캠페인에 설정되지 않았습니다. (sheet_id가 없습니다)"
      next
    end

    puts "--- [#{campaign.name}] 캠페인 이메일 발송 대상 보고서 ---"
    puts "구글 시트 URL: #{campaign.sheet_url}"
    puts "---------------------------------------------------"
    puts "기준: J열='TRUE' 또는 'FALSE', K열=비어있음"
    puts "---------------------------------------------------"

    service = GoogleSheetsService.new
    begin
      sheet_name = service.get_sheet_metadata(sheet_id)[:sheets].first[:title]
      range = "#{sheet_name}!A2:K" # K열까지 읽도록 확장
      rows = service.read_sheet(sheet_id, range)
    rescue Google::Apis::ClientError => e
      puts "구글 시트 접근 오류: #{e.message}"
      puts "URL과 공유 설정을 다시 확인해주세요."
      next
    end

    report_data = []

    rows.each do |row|
      name = row[1]
      email = row[3]
      is_selected_raw = row[9]  # J열
      mail_sent_str = row[10] # K열

      next unless email.present? && email.include?("@") && mail_sent_str.blank?
      
      # 문자열, 불리언 등 다양한 형태의 TRUE/FALSE를 모두 인식하도록 로직 강화
      decision = case is_selected_raw
                 when true, 'TRUE', 'true'
                   true
                 when false, 'FALSE', 'false'
                   false
                 else
                   nil # Undetermined
                 end

      status = if decision == true
                 "선정 (메일 발송 예정)"
               elsif decision == false
                 "미선정 (메일 발송 예정)"
               else
                 "선정/미선정 미지정"
               end
      
      report_data << { 이름: name, 이메일: email, 상태: status } if status.include?("예정")
    end

    if report_data.any?
      puts "총 #{report_data.count}명에게 이메일이 발송될 예정입니다."
      tp report_data
    else
      puts "새롭게 이메일을 발송할 대상이 없습니다."
      puts "(모든 지원자의 '선정 여부'가 지정되지 않았거나, 이미 메일이 발송되었습니다.)"
    end
  end

  desc "Analyzes and reports which applicants are being skipped and why."
  task analyze_skipped: :environment do
    campaign = Campaign.first
    unless campaign && campaign.sheet_id
      puts "캠페인 또는 시트 ID를 찾을 수 없습니다."
      next
    end

    puts "--- [#{campaign.name}] 캠페인 누락 지원자 분석 보고서 ---"
    puts "--------------------------------------------------------"

    service = GoogleSheetsService.new
    sheet_name = service.get_sheet_metadata(campaign.sheet_id)[:sheets].first[:title]
    range = "#{sheet_name}!A2:K"
    rows = service.read_sheet(campaign.sheet_id, range)

    skipped_applicants = []
    
    rows.each_with_index do |row, index|
      name = row[1]
      email = row[3]
      is_selected_str = row[9]
      mail_sent_str = row[10]

      reason = nil
      if !email.present? || !email.include?("@")
        reason = "D열: 이메일 주소 오류"
      elsif !mail_sent_str.blank?
        reason = "K열: 이미 처리됨 (메일 발송 완료)"
      elsif is_selected_str.blank?
        reason = "J열: 당첨여부 미지정"
      end

      skipped_applicants << { 행: index + 2, 이름: name, 사유: reason } if reason
    end

    if skipped_applicants.any?
      puts "총 #{skipped_applicants.count}명의 지원자가 아래 사유로 제외되었습니다."
      tp skipped_applicants, :행, :이름, :사유
    else
      puts "제외된 지원자가 없습니다. 모든 지원자가 처리 대상입니다."
    end
  end

  desc "Deeply inspects column J for applicants who are being skipped."
  task debug_column_j: :environment do
    campaign = Campaign.first
    unless campaign && campaign.sheet_id
      puts "캠페인 또는 시트 ID를 찾을 수 없습니다."
      next
    end

    puts "--- [#{campaign.name}] 캠페인 J열 심층 분석 보고서 ---"
    puts "--------------------------------------------------------"

    service = GoogleSheetsService.new
    sheet_name = service.get_sheet_metadata(campaign.sheet_id)[:sheets].first[:title]
    range = "#{sheet_name}!A2:K"
    rows = service.read_sheet(campaign.sheet_id, range)

    debug_data = []

    rows.each_with_index do |row, index|
      name = row[1]
      is_selected_raw = row[9] # J열의 원시 데이터

      # "선정", "미선정"이 아닌 경우만 분석
      unless ["선정", "미선정"].include?(is_selected_raw&.strip)
        debug_data << {
          행: index + 2,
          이름: name,
          J열_원시값: is_selected_raw.inspect, # .inspect로 실제 값을 정확히 표현
          데이터_타입: is_selected_raw.class,
          판단: "미지정으로 분류됨"
        }
      end
    end

    if debug_data.any?
      puts "'당첨여부 미지정'으로 처리된 지원자들의 J열 데이터 분석 결과입니다."
      tp debug_data, :행, :이름, :J열_원시값, :데이터_타입
    else
      puts "'당첨여부 미지정'으로 처리된 지원자가 없습니다."
    end
  end

  desc "Generates a full report of all applicants, showing their processing status and reasons for being skipped."
  task full_report: :environment do
    campaign = Campaign.first
    unless campaign && campaign.sheet_id
      puts "캠페인 또는 시트 ID를 찾을 수 없습니다."
      next
    end

    puts "--- [#{campaign.name}] 캠페인 전체 지원자 처리 현황 보고서 ---"
    
    service = GoogleSheetsService.new
    sheet_name = service.get_sheet_metadata(campaign.sheet_id)[:sheets].first[:title]
    range = "#{sheet_name}!A2:K"
    rows = service.read_sheet(campaign.sheet_id, range)

    puts "총 #{rows.count}명의 지원자 데이터를 분석합니다."
    puts "--------------------------------------------------------"

    report_data = []

    rows.each_with_index do |row, index|
      name = row[1]
      email = row[3]
      is_selected_raw = row[9]
      mail_sent_str = row[10]
      
      status = ""
      reason = ""

      # 1. 이메일 형식 확인
      if !email.present? || !email.include?('@')
        status = "누락"
        reason = "D열: 이메일 주소 오류"
      # 2. 이미 처리되었는지 확인
      elsif !mail_sent_str.blank?
        status = "누락"
        reason = "K열: 이미 처리됨"
      else
        # 3. 당첨 여부 판단
        decision = case is_selected_raw
                   when true, 'TRUE', 'true'
                   true
                 else # 체크된 경우를 제외한 모든 경우(FALSE, nil, 빈 값 등)를 미선정으로 간주
                   false
                 end

        if decision == true
          status = "처리 대상"
          reason = "선정 (메일 발송 예정)"
        elsif decision == false
          status = "처리 대상"
          reason = "미선정 (메일 발송 예정)"
        end
      end
      
      report_data << { 행: index + 2, 이름: name, 처리상태: status, 사유: reason }
    end

    tp report_data, :행, :이름, :처리상태, :사유
  end
end 