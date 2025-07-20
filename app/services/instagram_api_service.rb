class InstagramApiService
  include HTTParty
  base_uri 'https://graph.instagram.com'
  
  def initialize
    @app_id = ENV['INSTAGRAM_APP_ID']
    @app_secret = ENV['INSTAGRAM_APP_SECRET']
    @access_token = ENV['INSTAGRAM_ACCESS_TOKEN']
  end
  
  # 사용자 기본 정보 조회
  def get_user_info(username)
    return fallback_response("Instagram API 설정 필요") unless api_configured?
    
    begin
      # Instagram Basic Display API는 사용자명으로 직접 조회 불가
      # 대신 액세스 토큰으로 인증된 사용자 정보만 조회 가능
      
      response = self.class.get("/me", {
        query: {
          fields: 'id,username,account_type,media_count',
          access_token: @access_token
        },
        timeout: 10
      })
      
      if response.success?
        user_data = response.parsed_response
        
        # 미디어 정보 추가 조회
        media_response = get_user_media
        
        {
          success: true,
          data: {
            username: user_data['username'],
            followers_count: estimate_followers(user_data),
            media_count: user_data['media_count'] || 0,
            recent_media: media_response[:data] || [],
            account_type: user_data['account_type']
          }
        }
      else
        fallback_response("API 응답 오류: #{response.code}")
      end
      
    rescue => e
      Rails.logger.error "Instagram API 오류: #{e.message}"
      fallback_response("API 연결 실패")
    end
  end
  
  # 사용자 미디어 조회
  def get_user_media(limit = 10)
    return fallback_response("Instagram API 설정 필요") unless api_configured?
    
    begin
      response = self.class.get("/me/media", {
        query: {
          fields: 'id,caption,media_type,media_url,permalink,timestamp,like_count,comments_count',
          limit: limit,
          access_token: @access_token
        },
        timeout: 10
      })
      
      if response.success?
        media_data = response.parsed_response['data'] || []
        
        # 최근 5일 내 미디어 확인
        recent_media = media_data.select do |media|
          timestamp = DateTime.parse(media['timestamp']) rescue nil
          timestamp && timestamp >= 5.days.ago
        end
        
        {
          success: true,
          data: media_data,
          recent_media: recent_media,
          has_recent_activity: recent_media.any?
        }
      else
        fallback_response("미디어 조회 실패")
      end
      
    rescue => e
      Rails.logger.error "Instagram 미디어 API 오류: #{e.message}"
      fallback_response("미디어 조회 실패")
    end
  end
  
  # 인게이지먼트 계산
  def calculate_engagement(media_data, followers_count)
    return 0.0 if media_data.empty? || followers_count <= 0
    
    total_engagement = media_data.sum do |media|
      likes = media['like_count'] || 0
      comments = media['comments_count'] || 0
      likes + comments
    end
    
    avg_engagement = total_engagement.to_f / media_data.length
    engagement_rate = (avg_engagement / followers_count * 100).round(2)
    
    [engagement_rate, 15.0].min # 최대 15%로 제한
  end
  
  # Instagram 사용자명 추출 (URL에서)
  def extract_username_from_url(instagram_url)
    # https://www.instagram.com/username/ -> username
    # https://instagram.com/username -> username
    match = instagram_url.match(/instagram\.com\/([a-zA-Z0-9_.]+)/)
    match ? match[1] : nil
  end
  
  private
  
  def api_configured?
    @app_id.present? && @app_secret.present? && @access_token.present?
  end
  
  def estimate_followers(user_data)
    # Instagram Basic Display API는 팔로워 수를 제공하지 않음
    # 미디어 수와 계정 유형을 기반으로 추정
    media_count = user_data['media_count'] || 0
    account_type = user_data['account_type']
    
    case account_type
    when 'BUSINESS'
      # 비즈니스 계정은 일반적으로 더 많은 팔로워
      [media_count * 10, 50].max
    when 'CREATOR'
      # 크리에이터 계정
      [media_count * 15, 100].max
    else
      # 개인 계정
      [media_count * 5, 20].max
    end
  end
  
  def fallback_response(error_message)
    {
      success: false,
      error: error_message,
      data: {
        username: nil,
        followers_count: 0,
        media_count: 0,
        recent_media: [],
        account_type: 'PERSONAL'
      }
    }
  end
end