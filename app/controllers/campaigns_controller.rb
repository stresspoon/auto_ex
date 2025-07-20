class CampaignsController < ApplicationController
  before_action :set_campaign, only: [:show, :edit, :update, :destroy, :toggle_active, :test_email, :refresh]

  def index
    @campaigns = Campaign.all.order(created_at: :desc)
    @campaign_stats = {}

    @campaigns.each do |campaign|
      applicants = campaign.applicants
      @campaign_stats[campaign.id] = {
        total: applicants.count,
        verified: applicants.where.not(verified_at: nil).count,
        selected: applicants.where(status: 'selected').count,
        rejected: applicants.where(status: 'rejected').count,
        pending: applicants.where(status: 'pending').count,
        emails_sent: applicants.where.not(email_sent_at: nil).count
      }
    end
    
    # 대시보드 상단 통계 설정
    @today_applicants = Applicant.where(created_at: Date.current.all_day).count
    @selection_rate = calculate_overall_selection_rate
    @active_campaigns_count = Campaign.where(active: true).count
  end

  def show
    @applicants = @campaign.applicants.order(submitted_at: :desc)
    
    total_applicants = @campaign.applicants.count
    selected_applicants = @campaign.applicants.where(status: 'selected').count
    verified_applicants = @campaign.applicants.where.not(verified_at: nil).count
    selection_rate = total_applicants.zero? ? 0 : ((selected_applicants.to_f / total_applicants) * 100).round(1)
    
    @stats = {
      total_applicants: total_applicants,
      selected_count: selected_applicants,
      verified_count: verified_applicants,
      pending_count: total_applicants - verified_applicants,
      selection_rate: selection_rate
    }
  end

  def new
    @campaign = Campaign.new
  end

  def edit
  end

  def create
    @campaign = Campaign.new(campaign_params)
    
    # 기본 발송자 설정 자동 적용
    @campaign.sender_email = ENV['DEFAULT_SENDER_EMAIL'] || 'makefamilybrand@gmail.com'
    @campaign.sender_password = ENV['DEFAULT_SENDER_PASSWORD']
    
    if @campaign.save
      # .env 파일 업데이트는 더 이상 필요 없음 (대시보드에서 관리)
      
      # 캠페인 생성 후 즉시 동기화 시작
      @campaign.start_sync! if @campaign.active?
      redirect_to campaigns_path, notice: '캠페인이 성공적으로 생성되었습니다.'
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    # 기본 발송자 설정 자동 적용
    params[:campaign][:sender_email] = ENV['DEFAULT_SENDER_EMAIL'] || 'makefamilybrand@gmail.com'
    params[:campaign][:sender_password] = ENV['DEFAULT_SENDER_PASSWORD']
    
    if @campaign.update(campaign_params)
      # .env 파일 업데이트는 더 이상 필요 없음 (대시보드에서 관리)
      redirect_to @campaign, notice: '캠페인이 성공적으로 수정되었습니다.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @campaign.destroy
    redirect_to campaigns_path, notice: "캠페인 '#{@campaign.name}'이 성공적으로 삭제되었습니다."
  end

  def toggle_active
    @campaign.toggle!(:active)
    
    status_message = @campaign.active? ? "활성화" : "비활성화"
    redirect_to campaigns_path, notice: "캠페인 '#{@campaign.name}'이 #{status_message}되었습니다."
  end
  
  def test_email
    # 선택된 지원자 ID가 있으면 해당 지원자를 사용, 없으면 기존 로직
    if params[:applicant_id].present?
      test_applicant = @campaign.applicants.find_by(id: params[:applicant_id])
      
      unless test_applicant
        redirect_to @campaign, alert: "선택한 지원자를 찾을 수 없습니다."
        return
      end
      
      # 검증된 지원자인지 확인
      unless test_applicant.verified_at.present?
        redirect_to @campaign, alert: "선택한 지원자는 아직 검증이 완료되지 않았습니다."
        return
      end
    else
      # 기존 로직: 검증된 지원자 중 메일 미발송인 사람 찾기
      test_applicant = @campaign.applicants.where.not(verified_at: nil).where(email_sent_at: nil).first
    end
    
    if test_applicant
      begin
        # 테스트를 위해 이메일 발송 기록 임시 초기화 (실제 발송 후 다시 설정됨)
        original_email_sent_at = test_applicant.email_sent_at
        test_applicant.update!(email_sent_at: nil) if original_email_sent_at.present?
        
        EmailDispatcherJob.new.perform(test_applicant.id)
        
        redirect_to @campaign, notice: "#{test_applicant.name}님(#{test_applicant.status == 'selected' ? '선정자' : '미선정자'})에게 테스트 메일을 발송했습니다."
      rescue => e
        Rails.logger.error "Test email failed: #{e.message}"
        # 오류 발생 시 원래 상태로 복구
        test_applicant.update!(email_sent_at: original_email_sent_at) if original_email_sent_at.present?
        redirect_to @campaign, alert: "테스트 메일 발송 중 오류가 발생했습니다: #{e.message}"
      end
    else
      redirect_to @campaign, alert: "발송할 대상자가 없습니다. (검증 완료 + 이메일 미발송 조건)"
    end
  end
  
  def refresh
    # 1. 즉시 동기화 실행
    CampaignSyncJob.perform_now(@campaign.id)
    
    # 2. 메일 발송 기록 초기화 (DB 및 구글 시트)
    @campaign.applicants.update_all(email_sent_at: nil)
    
    begin
      service = GoogleSheetsService.new
      sheet_id = @campaign.sheet_id
      if sheet_id
        sheet_name = service.get_sheet_metadata(sheet_id)[:sheets].first[:title]
        clear_range = "#{sheet_name}!K2:K"
        clear_body = Google::Apis::SheetsV4::ClearValuesRequest.new
        service.clear_values(sheet_id, clear_range, clear_body)
      end
    rescue => e
      flash[:alert] = "구글 시트 초기화 중 오류가 발생했습니다: #{e.message}"
    end

    redirect_to @campaign, notice: '캠페인 정보를 성공적으로 새로고침했고, 모든 지원자가 이메일 발송 대기 상태로 초기화되었습니다.'
  end
  
  def update_sender_settings
    default_email = params[:default_sender_email]
    default_password = params[:default_sender_password]
    
    if default_email.present? && default_password.present?
      update_env_file_defaults(default_email, default_password)
      redirect_to root_path, notice: '기본 발송자 설정이 업데이트되었습니다.'
    else
      redirect_to root_path, alert: '이메일과 비밀번호를 모두 입력해주세요.'
    end
  end

  private

  def set_campaign
    @campaign = Campaign.find(params[:id])
  end

  def campaign_params
    params.require(:campaign).permit(
      :name, :sheet_url,
      # :naver_blog_check, :instagram_check, :threads_check, # 임시 비활성화
      # :recent_post_check, 
      :active,
      :selected_email_subject, :selected_email_body, 
      :rejected_email_subject, :rejected_email_body,
      :instagram_followers_threshold, :threads_followers_threshold, :naver_blog_followers_threshold
    )
  end

  def calculate_overall_selection_rate
    total_applicants = Applicant.count
    return 0 if total_applicants.zero?
    
    selected_applicants = Applicant.where(status: 'selected').count
    ((selected_applicants.to_f / total_applicants) * 100).round(1)
  end

  def update_env_file(campaign)
    env_file_path = Rails.root.join('.env')
    
    # 기존 .env 파일 읽기 또는 새로 생성
    env_content = File.exist?(env_file_path) ? File.read(env_file_path) : ""
    
    # SMTP 설정 업데이트
    smtp_user_line = "SMTP_USER_NAME=#{campaign.sender_email}"
    smtp_password_line = "SMTP_PASSWORD=#{campaign.sender_password}"
    
    # 기존 라인 제거
    env_content = env_content.gsub(/^SMTP_USER_NAME=.*\n?/, '')
    env_content = env_content.gsub(/^SMTP_PASSWORD=.*\n?/, '')
    
    # 새 라인 추가
    env_content += "\n" unless env_content.end_with?("\n") || env_content.empty?
    env_content += "#{smtp_user_line}\n"
    env_content += "#{smtp_password_line}\n"
    
    # .env 파일에 쓰기
    File.write(env_file_path, env_content)
    
    # 환경변수 즉시 반영
    ENV['SMTP_USER_NAME'] = campaign.sender_email
    ENV['SMTP_PASSWORD'] = campaign.sender_password
    
    Rails.logger.info "Updated .env file with SMTP credentials for #{campaign.sender_email}"
  rescue => e
    Rails.logger.error "Failed to update .env file: #{e.message}"
  end
  
  def update_env_file_defaults(email, password)
    env_path = Rails.root.join('.env')
    
    # .env 파일 읽기
    env_content = File.exist?(env_path) ? File.read(env_path) : ""
    
    # 기존 DEFAULT_SENDER_EMAIL 라인 찾아서 업데이트 또는 추가
    if env_content.match(/^DEFAULT_SENDER_EMAIL=/)
      env_content.gsub!(/^DEFAULT_SENDER_EMAIL=.*$/, "DEFAULT_SENDER_EMAIL=#{email}")
    else
      env_content += "\nDEFAULT_SENDER_EMAIL=#{email}"
    end
    
    # 기존 DEFAULT_SENDER_PASSWORD 라인 찾아서 업데이트 또는 추가
    if env_content.match(/^DEFAULT_SENDER_PASSWORD=/)
      env_content.gsub!(/^DEFAULT_SENDER_PASSWORD=.*$/, "DEFAULT_SENDER_PASSWORD=#{password}")
    else
      env_content += "\nDEFAULT_SENDER_PASSWORD=#{password}"
    end
    
    # .env 파일에 쓰기
    File.write(env_path, env_content)
    
    # 환경변수 즉시 업데이트
    ENV['DEFAULT_SENDER_EMAIL'] = email
    ENV['DEFAULT_SENDER_PASSWORD'] = password
    
    Rails.logger.info "[CampaignsController] 기본 발송자 설정 업데이트: #{email}"
  end
end