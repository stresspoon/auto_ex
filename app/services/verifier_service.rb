class VerifierService
  VERIFIER_MAPPING = {
    instagram: Verifiers::InstagramVerifier,
    threads: Verifiers::ThreadsVerifier,
    naver_blog: Verifiers::NaverBlogVerifier
  }.freeze

  def self.verify(applicant, campaign, scraped_data = {})
    results = {}
    settings = campaign.cached_settings # DB 대신 캐시에서 설정 로드

    VERIFIER_MAPPING.each do |platform, verifier_class|
      # 캐시된 설정 사용
      check_enabled = settings[:"#{platform}_check"]
      url = applicant.send("#{platform}_url")

      if check_enabled && url.present?
        data = scraped_data.dig(platform, url)
        # 검증기에 캠페인 설정 전달
        results[platform] = verifier_class.new(url, data).verify(settings)
      end
    end

    results
  end
end 