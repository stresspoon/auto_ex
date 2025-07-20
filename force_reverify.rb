#!/usr/bin/env ruby

# 강제 전체 재검증
ENV['RAILS_ENV'] ||= 'development'
require_relative 'config/environment'

puts "🔄 강제 전체 재검증 실행"
puts "새로운 기준: 블로그 방문자 300명, 인스타 인게이지먼트 5%, 스레드 500명, 최근 5일 내 활동"
puts "=" * 70

campaign = Campaign.where(active: true).first

puts "캠페인: #{campaign.name}"
puts "신청자 수: #{campaign.applicants.count}명"
puts

# 1. 모든 신청자 검증 상태 초기화
puts "1. 검증 상태 초기화"
campaign.applicants.update_all(verified: false, selected: false, validation_result: nil)
puts "✅ 초기화 완료"
puts

# 2. 각 신청자별로 개별 검증 실행
puts "2. 개별 검증 실행"
campaign.applicants.each do |applicant|
  puts "  #{applicant.name} 검증 중..."
  
  if applicant.has_sns_urls?
    begin
      VerifySnsJob.new.perform(applicant.id)
      applicant.reload
      
      status = applicant.selected? ? '✅ 당첨' : '❌ 탈락'
      puts "    결과: #{status}"
      
      if applicant.validation_result.present?
        result = applicant.validation_result.with_indifferent_access
        
        # 각 플랫폼별 결과 요약
        if result[:instagram]
          ig_result = result[:instagram]
          ig_status = ig_result[:passed] ? '✅' : '❌'
          details = ig_result[:details]
          if details
            puts "    인스타그램: #{ig_status} (팔로워: #{details[:follower_count]}명, 인게이지먼트: #{details[:engagement_rate]}%, 최근활동: #{details[:recent_activity] ? '✅' : '❌'})"
          else
            puts "    인스타그램: #{ig_status}"
          end
        end
        
        if result[:threads]
          th_result = result[:threads]
          th_status = th_result[:passed] ? '✅' : '❌'
          details = th_result[:details]
          if details
            puts "    스레드: #{th_status} (팔로워: #{details[:follower_count]}명, 최근활동: #{details[:recent_activity] ? '✅' : '❌'})"
          else
            puts "    스레드: #{th_status}"
          end
        end
        
        if result[:naver_blog]
          nb_result = result[:naver_blog]
          nb_status = nb_result[:passed] ? '✅' : '❌'
          details = nb_result[:details]
          if details
            puts "    네이버블로그: #{nb_status} (방문자: #{details[:visitor_count]}명, 최근활동: #{details[:recent_activity] ? '✅' : '❌'})"
          else
            puts "    네이버블로그: #{nb_status}"
          end
        end
        
        # 탈락 사유 표시
        unless applicant.selected?
          fail_reasons = []
          
          if result[:instagram] && !result[:instagram][:passed]
            ig_details = result[:instagram][:details]
            if ig_details && ig_details[:reasons]
              ig_fail_reasons = ig_details[:reasons].select { |r| r.include?('부족') || r.include?('없음') || r.include?('불가') }
              fail_reasons.concat(ig_fail_reasons)
            end
          end
          
          if result[:threads] && !result[:threads][:passed] 
            th_details = result[:threads][:details]
            if th_details && th_details[:reasons]
              th_fail_reasons = th_details[:reasons].select { |r| r.include?('부족') || r.include?('없음') || r.include?('불가') }
              fail_reasons.concat(th_fail_reasons)
            end
          end
          
          if fail_reasons.any?
            puts "    탈락사유: #{fail_reasons.join(', ')}"
          end
        end
        
      else
        puts "    검증 결과 없음"
      end
      
    rescue => e
      puts "    ❌ 검증 오류: #{e.message}"
    end
  else
    puts "    ❌ SNS URL 없음"
  end
  
  puts
end

# 3. 최종 통계
puts "3. 최종 결과"
total = campaign.applicants.count
verified = campaign.applicants.where(verified: true).count
selected = campaign.applicants.where(selected: true).count
rejected = campaign.applicants.where(verified: true, selected: false).count

puts "총 신청자: #{total}명"
puts "검증 완료: #{verified}명"
puts "✅ 당첨: #{selected}명"
puts "❌ 탈락: #{rejected}명"

if selected > 0
  puts "\n당첨자 목록:"
  campaign.applicants.where(selected: true).each do |winner|
    puts "  ✅ #{winner.name} (#{winner.email})"
  end
end

puts "\n" + "=" * 70
puts "강제 재검증 완료!"
puts "=" * 70