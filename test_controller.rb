#!/usr/bin/env ruby

# 컨트롤러 직접 테스트
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "🔍 CampaignsController 직접 테스트"
puts "=" * 50

begin
  # CampaignsController#index 메서드와 동일한 로직
  puts "1. CampaignsController#index 로직 테스트"
  
  @campaigns = Campaign.all.order(created_at: :desc)
  @campaign_stats = {}

  @campaigns.each do |campaign|
    puts "  처리 중: #{campaign.name}"
    
    applicants = campaign.applicants
    @campaign_stats[campaign.id] = {
      total: applicants.count,
      verified: applicants.where(verified: true).count,
      selected: applicants.where(selected: true).count,
      emails_sent: applicants.where.not(email_sent_at: nil).count
    }
    
    puts "    - 총 신청자: #{@campaign_stats[campaign.id][:total]}명"
    puts "    - 검증완료: #{@campaign_stats[campaign.id][:verified]}명"
    puts "    - 선정: #{@campaign_stats[campaign.id][:selected]}명"
    puts "    - 이메일 발송: #{@campaign_stats[campaign.id][:emails_sent]}명"
  end
  
  puts "  ✅ index 메서드 로직 성공"
  
rescue => e
  puts "  ❌ index 메서드 오류: #{e.message}"
  puts "     #{e.backtrace.first(5).join("\n     ")}"
end

begin
  puts "\n2. CampaignsController#show 로직 테스트"
  
  @campaign = Campaign.first
  if @campaign
    puts "  테스트 캠페인: #{@campaign.name}"
    
    @applicants = @campaign.applicants.order(created_at: :desc)
    
    total_applicants = @campaign.applicants.count
    selected_applicants = @campaign.applicants.where(selected: true).count
    verified_applicants = @campaign.applicants.where(verified: true).count
    selection_rate = total_applicants.zero? ? 0 : ((selected_applicants.to_f / total_applicants) * 100).round
    
    @stats = {
      total_applicants: total_applicants,
      selected_count: selected_applicants,
      verified_count: verified_applicants,
      pending_count: total_applicants - verified_applicants,
      selection_rate: selection_rate
    }
    
    puts "    - 총 신청자: #{@stats[:total_applicants]}명"
    puts "    - 선정: #{@stats[:selected_count]}명"
    puts "    - 검증완료: #{@stats[:verified_count]}명"
    puts "    - 대기: #{@stats[:pending_count]}명"
    puts "    - 선정률: #{@stats[:selection_rate]}%"
    
    puts "  ✅ show 메서드 로직 성공"
  else
    puts "  ❌ 테스트할 캠페인이 없습니다"
  end
  
rescue => e
  puts "  ❌ show 메서드 오류: #{e.message}"
  puts "     #{e.backtrace.first(5).join("\n     ")}"
end

puts "\n" + "=" * 50
puts "컨트롤러 테스트 완료"