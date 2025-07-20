# Verifiers::Base
def verify(settings)
  raise NotImplementedError
end

# Verifiers::InstagramVerifier
def verify(settings)
  data = @scraped_data || ScrapingService.get_profile_data(@url)
  follower_count = data[:follower_count].to_i
  
  # 캐시된 설정에서 팔로워 기준값 사용
  threshold = settings[:instagram_followers_threshold].to_i
  passed = follower_count >= threshold

  {
    passed: passed,
    follower_count: follower_count,
    post_count: data[:post_count].to_i,
    required_followers: threshold
  }
end

# Verifiers::ThreadsVerifier
def verify(settings)
  data = @scraped_data || ScrapingService.get_profile_data(@url)
  follower_count = data[:follower_count].to_i
  
  # 캐시된 설정에서 팔로워 기준값 사용
  threshold = settings[:threads_followers_threshold].to_i
  passed = follower_count >= threshold

  {
    passed: passed,
    follower_count: follower_count,
    post_count: data[:post_count].to_i,
    required_followers: threshold
  }
end 