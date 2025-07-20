require 'net/http'
require 'uri'
require 'nokogiri'

module Verifiers
  class NaverBlogVerifier < Base
    def verify
      uri = URI.parse(@url)
      unless uri.host&.include?('blog.naver.com') || uri.host&.include?('m.blog.naver.com')
        return failure({ url: @url, error: "Invalid Naver blog URL" })
      end
      
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true if uri.scheme == 'https'
      response = http.get(uri.path || '/')
      
      unless response.code == '200'
        return failure({ url: @url, error: "HTTP #{response.code}" })
      end
      
      doc = Nokogiri::HTML(response.body)
      post_count = doc.css('.se-main-container, .se-component, .post').length
      
      passed = post_count >= 3
      reasons = passed ? ["충분한 포스트 수 (#{post_count}개)"] : ["포스트 부족 (#{post_count}개, 최소 3개 필요)"]
      
      details = {
        post_count: post_count,
        reasons: reasons,
        url: @url
      }
      
      passed ? success(details) : failure(details)
      
    rescue => e
      Rails.logger.error "Naver blog verification failed: #{e.message}"
      failure({ url: @url, error: "Verification failed: #{e.message}" })
    end
  end
end 