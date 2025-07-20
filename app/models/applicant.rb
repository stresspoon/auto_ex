class Applicant < ApplicationRecord
  belongs_to :campaign
  validates :email, presence: true, uniqueness: { scope: :campaign_id }

  scope :selected, -> { where(status: 'selected') }
  scope :rejected, -> { where(status: 'rejected') }
  scope :pending,  -> { where(status: 'pending') }

  def selected?
    status == 'selected'
  end

  def rejected?
    status == 'rejected'
  end

  def pending?
    status == 'pending'
  end

  def verification_summary
    return nil unless validation_result.present?
    
    results = validation_result.with_indifferent_access
    summary = []
    
    # 중복 체크
    if results[:duplicate]
      return "❌ 중복 신청 (최초: Row #{results[:original_row]})"
    end
    
    # SNS 중복 체크
    if results[:sns_duplicate]
      return "❌ #{results[:platform]} 중복 (최초: Row #{results[:original_row]})"
    end
    
    # 각 플랫폼별 검증 결과
    %w[naver_blog instagram threads].each do |platform|
      if results[platform]
        platform_result = results[platform]
        status = platform_result[:passed] ? '✅' : '❌'
        platform_name = case platform
                        when 'naver_blog' then '네이버 블로그'
                        when 'instagram' then '인스타그램'
                        when 'threads' then '스레드'
                        end
        summary << "#{platform_name}: #{status}"
      end
    end
    
    summary.any? ? summary.join(' | ') : nil
  end
end
