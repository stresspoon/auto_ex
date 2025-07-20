#!/usr/bin/env ruby

# 대시보드 오류 테스트
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "🔍 대시보드 오류 테스트"
puts "=" * 50

begin
  puts "1. Applicant 모델 테스트"
  
  # Applicant 클래스 로드 테스트
  applicant_class = Applicant
  puts "  ✅ Applicant 클래스 로드 성공"
  
  # 컬럼 확인
  puts "  📋 Applicant 컬럼:"
  Applicant.column_names.each do |col|
    puts "    - #{col}"
  end
  
  # 데이터 확인
  applicant_count = Applicant.count
  puts "  📊 신청자 수: #{applicant_count}명"
  
  if applicant_count > 0
    sample = Applicant.first
    puts "  📄 샘플 데이터:"
    puts "    - 이름: #{sample.name}"
    puts "    - 이메일: #{sample.email}"
    puts "    - 검증됨: #{sample.verified?}"
    puts "    - 선정됨: #{sample.selected?}"
  end
  
rescue => e
  puts "  ❌ Applicant 모델 오류: #{e.message}"
  puts "     #{e.backtrace.first(3).join("\n     ")}"
end

begin
  puts "\n2. Campaign 모델 테스트"
  
  campaign_count = Campaign.count
  puts "  📊 캠페인 수: #{campaign_count}개"
  
  Campaign.all.each do |campaign|
    puts "  📋 캠페인: #{campaign.name}"
    puts "    - 활성: #{campaign.active?}"
    puts "    - 신청자: #{campaign.applicants.count}명"
  end
  
rescue => e
  puts "  ❌ Campaign 모델 오류: #{e.message}"
  puts "     #{e.backtrace.first(3).join("\n     ")}"
end

begin
  puts "\n3. 컨트롤러 로직 시뮬레이션"
  
  # CampaignsController#index와 유사한 로직
  @campaigns = Campaign.includes(:applicants).all
  puts "  ✅ Campaign 쿼리 성공"
  
  @campaigns.each do |campaign|
    applicants = campaign.applicants
    verified_count = applicants.where(verified: true).count
    selected_count = applicants.where(selected: true).count
    
    puts "  📋 #{campaign.name}:"
    puts "    - 총 신청자: #{applicants.count}명"
    puts "    - 검증완료: #{verified_count}명"
    puts "    - 선정: #{selected_count}명"
  end
  
rescue => e
  puts "  ❌ 컨트롤러 로직 오류: #{e.message}"
  puts "     #{e.backtrace.first(3).join("\n     ")}"
end

begin
  puts "\n4. 메서드 호출 테스트"
  
  if Applicant.count > 0
    sample = Applicant.first
    
    puts "  📋 메서드 테스트:"
    puts "    - has_sns_urls?: #{sample.has_sns_urls?}"
    puts "    - verification_status: #{sample.verification_status}"
    
    summary = sample.verification_summary
    puts "    - verification_summary: #{summary&.first(50)}..." if summary
    
  else
    puts "  ❌ 테스트할 신청자가 없습니다"
  end
  
rescue => e
  puts "  ❌ 메서드 호출 오류: #{e.message}"
  puts "     #{e.backtrace.first(3).join("\n     ")}"
end

puts "\n" + "=" * 50
puts "테스트 완료"