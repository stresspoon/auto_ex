#!/usr/bin/env ruby

# 자동화 시스템 상태 확인
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "🔍 자동화 시스템 상태 확인"
puts "=" * 60
puts

# 1. BackgroundScheduler 상태 확인
puts "1️⃣ BackgroundScheduler 상태"
begin
  scheduler = BackgroundScheduler.instance
  puts "  ✅ BackgroundScheduler 인스턴스 생성 성공"
  puts "  📊 실행 상태: #{scheduler.running? ? '🟢 실행중' : '🔴 중지됨'}"
  
  if !scheduler.running?
    puts "  🔄 스케줄러 시작 중..."
    scheduler.start
    sleep(1)
    puts "  📊 새로운 상태: #{scheduler.running? ? '🟢 실행중' : '🔴 여전히 중지됨'}"
  end
rescue => e
  puts "  ❌ BackgroundScheduler 오류: #{e.message}"
end

puts "\n2️⃣ 활성 캠페인 확인"
active_campaigns = Campaign.where(active: true)
puts "  📊 활성 캠페인 수: #{active_campaigns.count}개"

active_campaigns.each do |campaign|
  puts "  📋 #{campaign.name}"
  puts "    - Sheet ID: #{campaign.sheet_id.present? ? campaign.sheet_id : '❌ 없음'}"
  puts "    - 신청자: #{campaign.applicants.count}명"
  puts "    - 미검증: #{campaign.applicants.where(verified: false).count}명"
end

puts "\n3️⃣ 최근 동기화 로그 확인"
log_file = Rails.root.join('log/development.log')
if File.exist?(log_file)
  puts "  📄 최근 로그에서 동기화 관련 내용 검색..."
  
  # 최근 100줄에서 동기화 관련 로그 찾기
  recent_logs = `tail -n 100 #{log_file} | grep -E '(BackgroundScheduler|GoogleSheetSync|VerifySns)'`
  
  if recent_logs.present?
    puts "  📋 최근 동기화 활동:"
    recent_logs.lines.last(5).each { |line| puts "    #{line.strip}" }
  else
    puts "  ❌ 최근 동기화 로그가 없습니다"
  end
end

puts "\n4️⃣ 수동 동기화 테스트"
if active_campaigns.any?
  test_campaign = active_campaigns.first
  puts "  🧪 테스트 캠페인: #{test_campaign.name}"
  
  begin
    puts "  🔄 구글 시트 동기화 실행..."
    CampaignSyncJob.new.perform(test_campaign.id)
    puts "  ✅ 동기화 성공!"
    
    # 미검증 신청자 확인
    unverified = test_campaign.applicants.where(verified: false).where.not(instagram_url: nil)
    if unverified.any?
      puts "  🔍 미검증 신청자 #{unverified.count}명 발견"
      
      # 한 명만 테스트
      test_applicant = unverified.first
      puts "  🧪 #{test_applicant.name} 검증 테스트..."
      VerifyApplicantJob.new.perform(test_applicant.id)
      test_applicant.reload
      
      puts "  📊 검증 결과: #{test_applicant.verified? ? '✅ 검증됨' : '❌ 실패'}"
      puts "  📊 선정 결과: #{test_applicant.selected? ? '✅ 당첨' : '❌ 탈락'}"
    else
      puts "  ✅ 모든 신청자가 이미 검증됨"
    end
    
  rescue => e
    puts "  ❌ 동기화 오류: #{e.message}"
  end
end

puts "\n5️⃣ 자동화 설정 권장사항"
puts "  💡 자동화가 작동하지 않는다면:"
puts "     1. Rails 서버 재시작: rails restart"
puts "     2. 또는 Rails 콘솔에서: BackgroundScheduler.instance.start"
puts "     3. 캠페인이 '활성' 상태인지 확인"
puts "     4. Google Sheets API 자격증명 확인"

puts "\n" + "=" * 60
puts "✅ 자동화 시스템 확인 완료!"
puts "=" * 60