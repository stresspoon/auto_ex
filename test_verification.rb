#!/usr/bin/env ruby

# Rails 환경 로드
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "=" * 60
puts "전체 캠페인 신청자 재검증 실행"
puts "업데이트된 기준: 블로그 방문자 300명, 인스타 인게이지먼트 5%, 스레드 500명, 최근 5일 내 활동"
puts "=" * 60
puts

campaign = Campaign.first
if campaign
  puts "=== 캠페인 정보 ==="
  puts "캠페인: #{campaign.name}"
  puts "신청자 수: #{campaign.applicants.count}명"
  puts

  puts "=== 검증 상태 초기화 ==="
  # 모든 신청자의 검증 상태 초기화
  campaign.applicants.update_all(verified: false, selected: false, validation_result: nil)
  puts "모든 신청자 검증 상태 초기화 완료"
  puts

  puts "=== 구글 시트 동기화 및 검증 실행 ==="
  begin
    GoogleSheetSyncJob.new.perform(campaign.id)
    puts "✅ 검증 완료!"
  rescue => e
    puts "❌ 검증 중 오류 발생: #{e.message}"
    puts e.backtrace.first(3).join("\n")
  end
  puts

  # 결과 확인
  puts "=== 검증 결과 ==="
  campaign.applicants.reload.each do |applicant|
    status = applicant.selected? ? '✅ 당첨' : '❌ 탈락'
    puts "#{applicant.name} (Row #{applicant.sheet_row}): #{status}"
    
    if applicant.validation_result.present?
      result = applicant.validation_result.with_indifferent_access
      if result[:duplicate]
        puts "  -> 중복 신청 (원본: Row #{result[:original_row]})"
      elsif result[:sns_duplicate]
        puts "  -> #{result[:platform]} 중복 (원본: Row #{result[:original_row]})"
      else
        summary = applicant.verification_summary
        puts "  -> #{summary}" if summary.present?
      end
    end
  end

  puts
  puts "=== 통계 ==="
  total = campaign.applicants.count
  verified = campaign.applicants.where(verified: true).count
  selected = campaign.applicants.where(selected: true).count
  rejected = campaign.applicants.where(verified: true, selected: false).count

  puts "총 신청자: #{total}명"
  puts "검증 완료: #{verified}명"
  puts "✅ 당첨: #{selected}명"
  puts "❌ 탈락: #{rejected}명"

else
  puts "❌ 캠페인을 찾을 수 없습니다."
end

puts "=" * 60
puts "검증 완료!"
puts "=" * 60