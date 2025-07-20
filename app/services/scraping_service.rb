require 'selenium-webdriver'
require 'webdrivers'

class ScrapingService
  # 여러 URL을 한 번에 처리하는 배치 메소드
  def self.get_batch_profile_data(urls)
    return {} if urls.blank?

    # 로컬 크롬 버전에 맞는 드라이버를 사용하도록 설정
    Webdrivers::Chromedriver.required_version = '114.0.5735.90' # 안정적인 버전으로 지정

    options = Selenium::WebDriver::Chrome::Options.new
    options.add_argument('--headless')
    options.add_argument('--no-sandbox')
    options.add_argument('--disable-dev-shm-usage')
    options.add_argument('user-agent=Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.114 Safari/537.36')

    driver = Selenium::WebDriver::for :chrome, options: options
    wait = Selenium::WebDriver::Wait.new(timeout: 10)
    
    results = {}

    urls.each do |url|
      driver.get(url)
      wait.until { driver.execute_script("return document.readyState") == "complete" }
      
      if url.include?('instagram.com')
        results[url] = extract_instagram_data(driver)
      elsif url.include?('threads.net') || url.include?('threads.com')
        results[url] = extract_threads_data(driver)
      end
    end
    
    results
    
  ensure
    driver&.quit
  end
  
  # 기존 단일 URL 처리 메소드는 배치 메소드를 호출하도록 변경
  def self.get_profile_data(url)
    get_batch_profile_data([url])[url]
  end
  
  private
  
  def self.extract_instagram_data(driver)
    followers = 0
    posts = 0
    
    begin
      list_items = driver.find_elements(css: 'li span')
      list_items.each do |item|
        text = item.text.downcase
        if text.include?('followers')
          followers = item.find_element(css: 'span').text.gsub(',', '').to_i
        elsif text.include?('posts')
          posts = item.find_element(css: 'span').text.gsub(',', '').to_i
        end
      end
    rescue
      # Fallback
    end
    
    { follower_count: followers, post_count: posts }
  end
  
  def self.extract_threads_data(driver)
    followers = 0
    posts = 0
    
    begin
      text_content = driver.find_element(css: 'body').text
      
      followers_match = text_content.match(/(\d+(?:,\d+)?(?:K|M)?)\s*followers/i)
      followers = parse_follower_count(followers_match&.captures&.first)
      
      posts_match = text_content.match(/(\d+(?:,\d+)?(?:K|M)?)\s*threads/i)
      posts = posts_match&.captures&.first.to_i
    rescue
      # Fallback
    end
    
    { follower_count: followers, post_count: posts }
  end

  def self.parse_follower_count(text)
    return 0 unless text
    text = text.to_s.strip.upcase
    if text.end_with?('K')
      text.chomp('K').to_f * 1_000
    elsif text.end_with?('M')
      text.chomp('M').to_f * 1_000_000
    else
      text.gsub(',', '').to_i
    end
  end
end 