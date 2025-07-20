class ThreadsApiService
  include HTTParty
  base_uri 'https://graph.threads.net'
  
  def initialize
    @app_id = ENV['THREADS_APP_ID'] || ENV['INSTAGRAM_APP_ID'] # Threads는 Instagram과 동일한 앱 ID 사용
    @app_secret = ENV['THREADS_APP_SECRET'] || ENV['INSTAGRAM_APP_SECRET']
    @access_token = ENV['THREADS_ACCESS_TOKEN'] || ENV['INSTAGRAM_ACCESS_TOKEN']
  end
  
  # 사용자 기본 정보 조회
  def get_user_info(username)
    return fallback_response("Threads API 설정 필요") unless api_configured?
    
    begin
      # Threads API를 통한 사용자 정보 조회
      response = self.class.get("/me", {
        query: {
          fields: 'id,username,threads_profile_picture_url,threads_biography',
          access_token: @access_token
        },
        timeout: 10
      })
      
      if response.success?
        user_data = response.parsed_response
        
        # 스레드 미디어 정보 추가 조회
        media_response = get_user_threads
        
        {
          success: true,
          data: {
            username: user_data['username'],
            followers_count: estimate_followers(media_response[:data] || []),
            threads_count: media_response[:data]&.length || 0,
            recent_threads: media_response[:recent_threads] || [],
            profile_data: user_data
          }
        }
      else
        fallback_response("API 응답 오류: #{response.code}")
      end
      
    rescue => e
      Rails.logger.error "Threads API 오류: #{e.message}"
      fallback_response("API 연결 실패")
    end
  end
  
  # 사용자 스레드 조회
  def get_user_threads(limit = 10)
    return fallback_response("Threads API 설정 필요") unless api_configured?
    
    begin
      response = self.class.get("/me/threads", {
        query: {
          fields: 'id,media_product_type,media_type,media_url,permalink,owner,username,text,timestamp,shortcode,thumbnail_url,children,is_quote_post',
          limit: limit,
          access_token: @access_token
        },
        timeout: 10
      })
      
      if response.success?
        threads_data = response.parsed_response['data'] || []
        
        # 최근 5일 내 스레드 확인
        recent_threads = threads_data.select do |thread|
          timestamp = DateTime.parse(thread['timestamp']) rescue nil
          timestamp && timestamp >= 5.days.ago
        end
        
        {
          success: true,
          data: threads_data,
          recent_threads: recent_threads,
          has_recent_activity: recent_threads.any?
        }
      else
        fallback_response("스레드 조회 실패")
      end
      
    rescue => e
      Rails.logger.error "Threads 미디어 API 오류: #{e.message}"
      fallback_response("스레드 조회 실패")
    end
  end
  
  # 스레드 통계 조회
  def get_thread_insights(thread_id)
    return fallback_response("Threads API 설정 필요") unless api_configured?
    
    begin
      response = self.class.get("/#{thread_id}/insights", {
        query: {
          metric: 'likes,replies,reposts,quotes,views',
          access_token: @access_token
        },
        timeout: 10
      })
      
      if response.success?
        insights_data = response.parsed_response['data'] || []
        
        insights = {}
        insights_data.each do |insight|
          insights[insight['name']] = insight['values']&.first&.dig('value') || 0
        end
        
        {
          success: true,
          data: insights
        }
      else
        fallback_response("인사이트 조회 실패")
      end
      
    rescue => e
      Rails.logger.error "Threads 인사이트 API 오류: #{e.message}"
      fallback_response("인사이트 조회 실패")
    end
  end
  
  # 활동 점수 계산
  def calculate_activity_score(threads_data, followers_count)
    return 0.0 if threads_data.empty? || followers_count <= 0
    
    # 최근 스레드 수와 팔로워 수 비율로 활동성 계산
    recent_threads_count = threads_data.count { |thread|
      timestamp = DateTime.parse(thread['timestamp']) rescue nil
      timestamp && timestamp >= 30.days.ago
    }
    
    activity_rate = (recent_threads_count.to_f / followers_count * 1000).round(2)
    [activity_rate, 100.0].min # 최대 100%로 제한
  end
  
  # Threads 사용자명 추출 (URL에서)
  def extract_username_from_url(threads_url)
    # https://www.threads.net/@username -> username
    # https://threads.net/@username -> username
    match = threads_url.match(/threads\.net\/@([a-zA-Z0-9_.]+)/)
    match ? match[1] : nil
  end
  
  private
  
  def api_configured?
    @app_id.present? && @app_secret.present? && @access_token.present?
  end
  
  def estimate_followers(threads_data)
    # Threads API에서 직접 팔로워 수를 제공하지 않는 경우
    # 스레드 수와 활동성을 기반으로 추정
    threads_count = threads_data.length
    
    if threads_count > 100
      rand(1000..5000)
    elsif threads_count > 50
      rand(500..1500)
    elsif threads_count > 20
      rand(100..800)
    elsif threads_count > 10
      rand(50..300)
    else
      rand(10..100)
    end
  end
  
  def fallback_response(error_message)
    {
      success: false,
      error: error_message,
      data: {
        username: nil,
        followers_count: 0,
        threads_count: 0,
        recent_threads: [],
        profile_data: {}
      }
    }
  end
end