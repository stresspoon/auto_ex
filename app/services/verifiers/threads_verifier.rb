require 'selenium-webdriver'

module Verifiers
  class ThreadsVerifier < Base
    def verify
      data = ScrapingService.get_profile_data(@url)
      follower_count = data[:follower_count] || 0
      post_count = data[:post_count] || 0
      
      passed = true
      reasons = []
      
      if follower_count >= 50
        reasons << "충분한 팔로워 수 (#{follower_count}명)"
      else
        passed = false
        reasons << "팔로워 부족 (#{follower_count}명, 최소 50명 필요)"
      end
      
      if post_count >= 5
        reasons << "충분한 스레드 수 (#{post_count}개)"
      else
        passed = false
        reasons << "스레드 부족 (#{post_count}개, 최소 5개 필요)"
      end
      
      details = {
        username: extract_username(@url),
        follower_count: follower_count,
        post_count: post_count,
        reasons: reasons,
        url: @url
      }
      
      passed ? success(details) : failure(details)
      
    rescue => e
      Rails.logger.error "Threads verification failed: #{e.message}"
      failure({ url: @url, error: "Verification failed: #{e.message}" })
    end
    
    private
    
    def extract_username(url)
      url.match(%r{threads\.(?:net|com)/@([^/?]+)})&.captures&.first
    end
  end
end 