#!/usr/bin/env ruby

# 활성 캠페인 재검증 실행
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "=" * 70
puts "🔄 활성 캠페인 재검증 실행"
puts "새로운 기준: 블로그 방문자 300명, 인스타 인게이지먼트 5%, 스레드 500명, 최근 5일 내 활동"
puts "=" * 70
puts

# 활성 캠페인 찾기
active_campaign = Campaign.where(active: true).first

if active_campaign.nil?
  puts "❌ 활성 캠페인이 없습니다."
  exit
end

puts "📋 캠페인: #{active_campaign.name}"
puts "📊 신청자 수: #{active_campaign.applicants.count}명"
puts "🔗 Sheet ID: #{active_campaign.sheet_id}"
puts

# 기존 신청자 상태 확인
puts "=== 기존 상태 ==="
active_campaign.applicants.each do |applicant|
  puts "#{applicant.name} (Row #{applicant.sheet_row}): #{applicant.selected? ? '✅ 당첨' : '❌ 탈락'}"
  if applicant.validation_result.present?
    summary = applicant.verification_summary
    puts "  -> #{summary}" if summary.present?
  end
end
puts

# 모든 신청자의 검증 상태 초기화
puts "🔄 검증 상태 초기화 중..."
active_campaign.applicants.update_all(verified: false, selected: false, validation_result: nil)
puts "✅ 초기화 완료"
puts

# 구글 시트 동기화 및 새로운 기준으로 검증
puts "🔍 새로운 기준으로 검증 실행 중..."
begin
  GoogleSheetSyncJob.new.perform(active_campaign.id)
  puts "✅ 검증 완료!"
rescue => e
  puts "❌ 검증 오류: #{e.message}"
  puts e.backtrace.first(3).join("\n")
end
puts

# 새로운 결과 확인
puts "=== 새로운 검증 결과 ==="
active_campaign.applicants.reload.each do |applicant|
  status = applicant.selected? ? '✅ 당첨' : '❌ 탈락'
  puts "#{applicant.name} (Row #{applicant.sheet_row}): #{status}"
  
  if applicant.validation_result.present?
    summary = applicant.verification_summary
    puts "  -> #{summary}" if summary.present?
    
    # 상세 검증 결과도 표시
    result = applicant.validation_result.with_indifferent_access
    
    if result[:instagram]
      details = result[:instagram][:details]
      if details && details[:reasons]
        puts "    인스타그램 상세: #{details[:reasons].join(', ')}"
      end
    end
    
    if result[:threads] 
      details = result[:threads][:details]
      if details && details[:reasons]
        puts "    스레드 상세: #{details[:reasons].join(', ')}"
      end
    end
  else
    puts "  -> 검증 결과 없음"
  end
  puts
end

# 최종 통계
puts "=== 최종 통계 ==="
total = active_campaign.applicants.count
verified = active_campaign.applicants.where(verified: true).count
selected = active_campaign.applicants.where(selected: true).count
rejected = active_campaign.applicants.where(verified: true, selected: false).count

puts "총 신청자: #{total}명"
puts "검증 완료: #{verified}명"
puts "✅ 당첨: #{selected}명"
puts "❌ 탈락: #{rejected}명"

# 탈락 사유 분석
duplicate_count = active_campaign.applicants.joins(:campaign)
                                           .where("validation_result::text LIKE ?", "%duplicate%")
                                           .count rescue 0
sns_duplicate_count = active_campaign.applicants.joins(:campaign)
                                                .where("validation_result::text LIKE ?", "%sns_duplicate%")
                                                .count rescue 0

puts "\n📊 탈락 사유:"
puts "- 이메일 중복: #{duplicate_count}명"
puts "- SNS 중복: #{sns_duplicate_count}명"
puts "- 기준 미달: #{rejected - duplicate_count - sns_duplicate_count}명"

puts "\n" + "=" * 70
puts "🏁 재검증 완료!"
puts "=" * 70