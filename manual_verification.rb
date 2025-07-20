#!/usr/bin/env ruby

# 모든 캠페인의 전체 신청자 재검증 스크립트

require_relative 'config/environment'

puts "=" * 60
puts "전체 캠페인 신청자 재검증 시작"
puts "업데이트된 기준: 블로그 방문자 300명, 인스타 인게이지먼트 5%, 스레드 500명, 최근 5일 내 활동"
puts "=" * 60
puts

# 모든 캠페인 조회
campaigns = Campaign.all
total_applicants = Applicant.count

puts "📊 전체 현황:"
puts "- 총 캠페인 수: #{campaigns.count}개"
puts "- 총 신청자 수: #{total_applicants}명"
puts

if campaigns.empty?
  puts "❌ 캠페인이 없습니다."
  exit
end

# 모든 신청자의 검증 상태 초기화
puts "🔄 모든 신청자 검증 상태 초기화 중..."
Applicant.update_all(verified: false, selected: false, validation_result: nil)
puts "✅ 초기화 완료"
puts

# 각 캠페인별로 재검증 실행
campaigns.each_with_index do |campaign, index|
  puts "📋 캠페인 #{index + 1}/#{campaigns.count}: #{campaign.name}"
  puts "   상태: #{campaign.active? ? '활성' : '비활성'}"
  puts "   신청자 수: #{campaign.applicants.count}명"
  
  begin
    # 구글 시트 동기화 및 검증 실행
    GoogleSheetSyncJob.new.perform(campaign.id)
    
    # 결과 요약
    verified_count = campaign.applicants.where(verified: true).count
    selected_count = campaign.applicants.where(selected: true).count
    rejected_count = campaign.applicants.where(verified: true, selected: false).count
    
    puts "   검증 완료: #{verified_count}명"
    puts "   ✅ 당첨: #{selected_count}명"
    puts "   ❌ 탈락: #{rejected_count}명"
    
    # 당첨자 상세 정보
    if selected_count > 0
      puts "   당첨자 목록:"
      campaign.applicants.where(selected: true).each do |applicant|
        puts "     - #{applicant.name} (Row #{applicant.sheet_row}): #{applicant.email}"
      end
    end
    
  rescue => e
    puts "   ❌ 오류 발생: #{e.message}"
  end
  
  puts
end

# 전체 결과 요약
puts "=" * 60
puts "🎯 전체 재검증 결과 요약"
puts "=" * 60

total_verified = Applicant.where(verified: true).count
total_selected = Applicant.where(selected: true).count
total_rejected = Applicant.where(verified: true, selected: false).count
total_pending = Applicant.where(verified: false).count

puts "📊 전체 통계:"
puts "- 총 신청자: #{total_applicants}명"
puts "- 검증 완료: #{total_verified}명"
puts "- ✅ 당첨: #{total_selected}명"
puts "- ❌ 탈락: #{total_rejected}명"
puts "- ⏳ 검증 대기: #{total_pending}명"
puts

# 탈락 사유별 통계
puts "📋 탈락 사유별 통계:"
duplicate_count = Applicant.joins(:campaign)
                          .where("validation_result::text LIKE ?", "%duplicate%")
                          .count
sns_duplicate_count = Applicant.joins(:campaign)
                              .where("validation_result::text LIKE ?", "%sns_duplicate%")
                              .count

puts "- 이메일 중복: #{duplicate_count}명"
puts "- SNS 중복: #{sns_duplicate_count}명"
puts "- 기준 미달: #{total_rejected - duplicate_count - sns_duplicate_count}명"
puts

# 플랫폼별 통계
naver_applicants = Applicant.where.not(naver_blog_url: [nil, '']).count
instagram_applicants = Applicant.where.not(instagram_url: [nil, '']).count
threads_applicants = Applicant.where.not(threads_url: [nil, '']).count

puts "📱 플랫폼별 신청자 수:"
puts "- 네이버 블로그: #{naver_applicants}명"
puts "- 인스타그램: #{instagram_applicants}명"
puts "- 스레드: #{threads_applicants}명"
puts

puts "=" * 60
puts "✅ 전체 재검증 완료!"
puts "=" * 60