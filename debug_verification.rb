#!/usr/bin/env ruby

# 검증 프로세스 디버깅
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "🔍 검증 프로세스 디버깅"
puts "=" * 50

campaign = Campaign.where(active: true).first

puts "캠페인: #{campaign.name}"
puts "Sheet ID: #{campaign.sheet_id}"
puts

# Google Sheets 연결 테스트
puts "1. Google Sheets 연결 테스트"
begin
  service = GoogleSheetsService.new
  puts "  ✅ GoogleSheetsService 초기화 성공"
  
  # 시트 데이터 읽기 테스트
  sheet_data = service.read_sheet(campaign.sheet_id, 'A:Z')
  puts "  ✅ 시트 데이터 읽기 성공"
  puts "  📊 시트 행 수: #{sheet_data&.length || 0}행"
  
  if sheet_data && sheet_data.length > 0
    puts "  📋 헤더: #{sheet_data[0]}"
    if sheet_data.length > 1
      puts "  📄 첫 번째 데이터: #{sheet_data[1]}"
    end
  end
rescue => e
  puts "  ❌ Google Sheets 오류: #{e.message}"
  puts "     #{e.backtrace.first}"
end

puts "\n2. 기존 신청자 데이터 확인"
campaign.applicants.each do |applicant|
  puts "  #{applicant.name}:"
  puts "    - 이메일: #{applicant.email}"
  puts "    - Sheet Row: #{applicant.sheet_row}"
  puts "    - 인스타그램 URL: #{applicant.instagram_url}"
  puts "    - 스레드 URL: #{applicant.threads_url}"
  puts "    - 네이버 블로그 URL: #{applicant.naver_blog_url}"
  puts "    - has_sns_urls?: #{applicant.has_sns_urls?}"
end

puts "\n3. 수동 검증 테스트"
test_applicant = campaign.applicants.first
if test_applicant && test_applicant.has_sns_urls?
  puts "테스트 신청자: #{test_applicant.name}"
  
  begin
    puts "  검증 시작..."
    VerifySnsJob.new.perform(test_applicant.id)
    test_applicant.reload
    
    puts "  검증 완료!"
    puts "  verified: #{test_applicant.verified?}"
    puts "  selected: #{test_applicant.selected?}"
    puts "  validation_result: #{test_applicant.validation_result}"
    
    if test_applicant.validation_result.present?
      result = test_applicant.validation_result.with_indifferent_access
      result.each do |key, value|
        puts "    #{key}: #{value}"
      end
    end
    
  rescue => e
    puts "  ❌ 검증 오류: #{e.message}"
    puts "     #{e.backtrace.first(3).join("\n     ")}"
  end
else
  puts "테스트할 신청자가 없거나 SNS URL이 없습니다."
end

puts "\n4. GoogleSheetSyncJob 테스트"
begin
  puts "  동기화 시작..."
  GoogleSheetSyncJob.new.perform(campaign.id)
  puts "  동기화 완료!"
  
  campaign.applicants.reload.each do |applicant|
    puts "  #{applicant.name}: verified=#{applicant.verified?}, selected=#{applicant.selected?}"
  end
  
rescue => e
  puts "  ❌ 동기화 오류: #{e.message}"
  puts "     #{e.backtrace.first(3).join("\n     ")}"
end

puts "\n" + "=" * 50
puts "디버깅 완료"