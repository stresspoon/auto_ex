class VerifyApplicantJob < ApplicationJob
  queue_as :default
  
  def perform(applicant_id)
    applicant = Applicant.find(applicant_id)
    campaign = applicant.campaign
    
    Rails.logger.info "Starting SNS verification for applicant: #{applicant.name} (#{applicant.email})"
    
    begin
      verification_results = {}
      platform_results = []
      
      # 인스타그램 검증
      if applicant.instagram_url.present?
        result = verify_instagram(applicant.instagram_url)
        verification_results[:instagram] = result
        platform_results << result[:passed]
      end
      
      # 스레드 검증
      if applicant.threads_url.present?
        result = verify_threads(applicant.threads_url)
        verification_results[:threads] = result
        platform_results << result[:passed]
      end
      
      # 네이버 블로그 검증
      if applicant.naver_blog_url.present?
        result = verify_naver_blog(applicant.naver_blog_url)
        verification_results[:naver_blog] = result
        platform_results << result[:passed]
      end
      
      # 모든 플랫폼이 통과해야 최종 통과 (AND 조건)
      passed_all = platform_results.any? && platform_results.all?
      
      # 결과 저장
      applicant.update!(
        verified: true,
        selected: passed_all,
        validation_result: verification_results,
        verified_at: Time.current
      )
      
      Rails.logger.info "SNS verification completed for applicant: #{applicant.name} - Result: #{passed_all ? 'PASSED' : 'FAILED'}"
      
    rescue => e
      Rails.logger.error "SNS verification failed for applicant #{applicant.id}: #{e.message}"
    end
  end
  
  private
  
  def verify_instagram(url)
    # 간단한 검증 로직 (실제로는 API나 스크래핑 사용)
    {
      passed: false,
      details: {
        url: url,
        follower_count: 0,
        engagement_rate: 0,
        reasons: ["Instagram 검증 기능 준비 중"]
      }
    }
  end
  
  def verify_threads(url)
    # 간단한 검증 로직
    {
      passed: false,
      details: {
        url: url,
        follower_count: 0,
        reasons: ["Threads 검증 기능 준비 중"]
      }
    }
  end
  
  def verify_naver_blog(url)
    # 간단한 검증 로직
    {
      passed: false,
      details: {
        url: url,
        visitor_count: 0,
        reasons: ["네이버 블로그 검증 기능 준비 중"]
      }
    }
  end
end