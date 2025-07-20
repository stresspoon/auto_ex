#!/usr/bin/env ruby

# 전체 시스템 작동 확인 스크립트
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "=" * 70
puts "🔍 전체 시스템 작동 상태 확인"
puts "=" * 70
puts

# 1. 데이터베이스 연결 확인
puts "📊 1. 데이터베이스 연결 확인"
begin
  ActiveRecord::Base.connection.execute("SELECT 1")
  puts "  ✅ 데이터베이스 연결 정상"
rescue => e
  puts "  ❌ 데이터베이스 연결 오류: #{e.message}"
end

# 2. 모델 확인
puts "\n📋 2. 데이터 모델 확인"
begin
  campaign_count = Campaign.count
  applicant_count = Applicant.count
  puts "  ✅ Campaign 모델: #{campaign_count}개"
  puts "  ✅ Applicant 모델: #{applicant_count}개"
rescue => e
  puts "  ❌ 모델 오류: #{e.message}"
end

# 3. Google Sheets 서비스 확인
puts "\n📄 3. Google Sheets 서비스 확인"
begin
  service = GoogleSheetsService.new
  puts "  ✅ GoogleSheetsService 초기화 성공"
rescue => e
  puts "  ❌ GoogleSheetsService 오류: #{e.message}"
  puts "    - 확인사항: GOOGLE_SERVICE_ACCOUNT_PATH 환경변수"
  puts "    - 확인사항: config/credentials/google_service_account.json 파일"
end

# 4. 캠페인 상세 정보
puts "\n🎯 4. 캠페인 상세 정보"
Campaign.all.each_with_index do |campaign, index|
  puts "  캠페인 #{index + 1}: #{campaign.name}"
  puts "    - 상태: #{campaign.active? ? '활성' : '비활성'}"
  puts "    - Sheet ID: #{campaign.sheet_id}"
  puts "    - 신청자 수: #{campaign.applicants.count}명"
  
  # 검증 상태별 통계
  verified_count = campaign.applicants.where(verified: true).count
  selected_count = campaign.applicants.where(selected: true).count
  rejected_count = campaign.applicants.where(verified: true, selected: false).count
  pending_count = campaign.applicants.where(verified: false).count
  
  puts "    - 검증완료: #{verified_count}명, 당첨: #{selected_count}명, 탈락: #{rejected_count}명, 대기: #{pending_count}명"
  
  # 플랫폼별 URL 통계
  naver_count = campaign.applicants.where.not(naver_blog_url: [nil, '']).count
  instagram_count = campaign.applicants.where.not(instagram_url: [nil, '']).count
  threads_count = campaign.applicants.where.not(threads_url: [nil, '']).count
  
  puts "    - SNS URL: 네이버 #{naver_count}명, 인스타 #{instagram_count}명, 스레드 #{threads_count}명"
  puts
end

# 5. Job 클래스 확인
puts "⚙️ 5. Job 클래스 확인"
job_classes = [
  'GoogleSheetSyncJob',
  'VerifySnsJob', 
  'UpdateGoogleSheetJob',
  'SendResultEmailJob',
  'ManualReverifyJob'
]

job_classes.each do |job_class|
  begin
    klass = job_class.constantize
    puts "  ✅ #{job_class}: 정상"
  rescue => e
    puts "  ❌ #{job_class}: 오류 - #{e.message}"
  end
end

# 6. BackgroundScheduler 확인
puts "\n🔄 6. BackgroundScheduler 확인"
begin
  scheduler = BackgroundScheduler.instance
  puts "  ✅ BackgroundScheduler 인스턴스 생성 성공"
  puts "  📊 실행 상태: #{scheduler.running? ? '실행중' : '중지됨'}"
rescue => e
  puts "  ❌ BackgroundScheduler 오류: #{e.message}"
end

# 7. 실제 신청자 데이터 샘플 확인
puts "\n👥 7. 신청자 데이터 샘플 확인"
if Applicant.count > 0
  sample_applicant = Applicant.first
  puts "  샘플 신청자: #{sample_applicant.name}"
  puts "    - 이메일: #{sample_applicant.email}"
  puts "    - 검증상태: #{sample_applicant.verified? ? '검증완료' : '미검증'}"
  puts "    - 선정상태: #{sample_applicant.selected? ? '당첨' : '탈락'}"
  puts "    - 네이버 블로그: #{sample_applicant.naver_blog_url.present? ? '있음' : '없음'}"
  puts "    - 인스타그램: #{sample_applicant.instagram_url.present? ? '있음' : '없음'}"
  puts "    - 스레드: #{sample_applicant.threads_url.present? ? '있음' : '없음'}"
  
  if sample_applicant.validation_result.present?
    puts "    - 검증결과:"
    result = sample_applicant.validation_result.with_indifferent_access
    result.each do |key, value|
      if value.is_a?(Hash)
        puts "      #{key}: #{value[:passed] ? '✅ 통과' : '❌ 실패'}"
        if value[:details].present?
          puts "        상세: #{value[:details]}"
        end
      else
        puts "      #{key}: #{value}"
      end
    end
  else
    puts "    - 검증결과: 없음"
  end
else
  puts "  ❌ 신청자 데이터가 없습니다."
end

# 8. verification_summary 메서드 테스트
puts "\n🔍 8. verification_summary 메서드 테스트"
if Applicant.count > 0
  Applicant.limit(3).each do |applicant|
    summary = applicant.verification_summary
    puts "  #{applicant.name}: #{summary || '검증 결과 없음'}"
  end
else
  puts "  ❌ 테스트할 신청자가 없습니다."
end

# 9. 환경 변수 확인
puts "\n🔧 9. 중요 환경 변수 확인"
env_vars = [
  'GOOGLE_SERVICE_ACCOUNT_PATH',
  'SMTP_USER_NAME',
  'SMTP_PASSWORD'
]

env_vars.each do |var|
  value = ENV[var]
  if value.present?
    masked_value = var.include?('PASSWORD') ? '*' * 8 : value[0..20] + '...'
    puts "  ✅ #{var}: #{masked_value}"
  else
    puts "  ❌ #{var}: 설정되지 않음"
  end
end

# 10. 실제 검증 테스트 (간단)
puts "\n🧪 10. 간단 검증 테스트"
if Campaign.exists? && Applicant.count > 0
  campaign = Campaign.first
  puts "  테스트 캠페인: #{campaign.name}"
  
  begin
    # 한 명의 신청자만 테스트
    test_applicant = campaign.applicants.first
    if test_applicant
      puts "  테스트 신청자: #{test_applicant.name}"
      
      # 검증 실행
      if test_applicant.has_sns_urls?
        puts "  SNS URL 검증 실행 중..."
        VerifySnsJob.new.perform(test_applicant.id)
        test_applicant.reload
        
        puts "  검증 완료: #{test_applicant.verified? ? '✅' : '❌'}"
        puts "  선정 결과: #{test_applicant.selected? ? '✅ 당첨' : '❌ 탈락'}"
        
        summary = test_applicant.verification_summary
        puts "  검증 요약: #{summary}" if summary.present?
      else
        puts "  ❌ SNS URL이 없어 검증할 수 없습니다."
      end
    end
  rescue => e
    puts "  ❌ 검증 테스트 오류: #{e.message}"
    puts "     #{e.backtrace.first}"
  end
else
  puts "  ❌ 테스트할 캠페인/신청자가 없습니다."
end

puts "\n" + "=" * 70
puts "🏁 시스템 확인 완료!"
puts "=" * 70