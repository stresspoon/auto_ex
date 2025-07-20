# config/routes.rb
Rails.application.routes.draw do
    root 'campaigns#index'
    
    resources :campaigns do
      member do
        patch :pause
        patch :resume
      end
      
      resources :stats, only: [:index]
    end
    
    # API endpoints for auto-refresh
    namespace :api do
      namespace :v1 do
        resources :campaigns, only: [:index] do
          member do
            get :stats
          end
        end
      end
    end
  end
  
  # app/controllers/campaigns_controller.rb
  class CampaignsController < ApplicationController
    before_action :set_campaign, only: [:show, :edit, :update, :destroy, :pause, :resume]
    
    def index
      @campaigns = Campaign.includes(:applicants).all
      @today_applicants = Applicant.where(created_at: Date.current.all_day).count
      @selection_rate = calculate_overall_selection_rate
      @active_campaigns_count = Campaign.active.count
    end
    
    def show
    end
    
    def new
      @campaign = Campaign.new
    end
    
    def edit
    end
    
    def create
      @campaign = Campaign.new(campaign_params)
      
      if @campaign.save
        redirect_to campaigns_path, notice: '캠페인이 성공적으로 생성되었습니다.'
      else
        render :new, status: :unprocessable_entity
      end
    end
    
    def update
      if @campaign.update(campaign_params)
        redirect_to campaigns_path, notice: '캠페인이 성공적으로 수정되었습니다.'
      else
        render :edit, status: :unprocessable_entity
      end
    end
    
    def destroy
      @campaign.destroy
      redirect_to campaigns_path, notice: '캠페인이 삭제되었습니다.'
    end
    
    def pause
      @campaign.update(active: false)
      redirect_to campaigns_path, notice: '캠페인이 일시정지되었습니다.'
    end
    
    def resume
      @campaign.update(active: true)
      redirect_to campaigns_path, notice: '캠페인이 재개되었습니다.'
    end
    
    private
    
    def set_campaign
      @campaign = Campaign.find(params[:id])
    end
    
    def campaign_params
      params.require(:campaign).permit(
        :name, :google_sheet_url, :check_naver_blog, 
        :check_instagram, :check_threads, 
        :selection_email_template, :rejection_email_template
      )
    end
    
    def calculate_overall_selection_rate
      total_applicants = Applicant.count
      return 0 if total_applicants.zero?
      
      selected_applicants = Applicant.where(selected: true).count
      ((selected_applicants.to_f / total_applicants) * 100).round(1)
    end
  end
  
  # app/models/campaign.rb
  class Campaign < ApplicationRecord
    has_many :applicants, dependent: :destroy
    
    validates :name, presence: true
    validates :google_sheet_url, presence: true, format: { with: URI::regexp }
    
    scope :active, -> { where(active: true) }
    scope :paused, -> { where(active: false) }
    
    def applicants_count
      applicants.count
    end
    
    def selection_rate
      return 0 if applicants_count.zero?
      
      selected_count = applicants.where(selected: true).count
      ((selected_count.to_f / applicants_count) * 100).round(1)
    end
    
    def verification_criteria
      criteria = []
      criteria << '네이버 블로그' if check_naver_blog?
      criteria << '인스타그램' if check_instagram?
      criteria << '스레드' if check_threads?
      criteria
    end
  end
  
  # app/models/applicant.rb
  class Applicant < ApplicationRecord
    belongs_to :campaign
    
    validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
    validates :name, presence: true
    
    scope :selected, -> { where(selected: true) }
    scope :rejected, -> { where(selected: false, verified: true) }
    scope :pending, -> { where(verified: false) }
    scope :recent, -> { order(created_at: :desc) }
    
    def verify!
      # SNS 검증 로직
      result = verify_sns_accounts
      
      update(
        verified: true,
        selected: result[:passed],
        verification_result: result[:details],
        verified_at: Time.current
      )
      
      # 3일 후 이메일 발송 스케줄링
      SendResultEmailJob.set(wait: 3.days).perform_later(self)
    end
    
    private
    
    def verify_sns_accounts
      passed = false
      details = {}
      
      if campaign.check_naver_blog? && naver_blog_url.present?
        details[:naver_blog] = verify_naver_blog
        passed ||= details[:naver_blog][:passed]
      end
      
      if campaign.check_instagram? && instagram_url.present?
        details[:instagram] = verify_instagram
        passed ||= details[:instagram][:passed]
      end
      
      if campaign.check_threads? && threads_url.present?
        details[:threads] = verify_threads
        passed ||= details[:threads][:passed]
      end
      
      { passed: passed, details: details }
    end
    
    def verify_naver_blog
      # 네이버 블로그 검증 로직 구현
      # 실제로는 웹 스크래핑이나 API 호출
      { passed: true, visitors: 350 }
    end
    
    def verify_instagram
      # 인스타그램 검증 로직 구현
      { passed: true, engagement_rate: 6.5 }
    end
    
    def verify_threads
      # 스레드 검증 로직 구현
      { passed: true, followers: 600 }
    end
  end
  
  # db/migrate/20240101000001_create_campaigns.rb
  class CreateCampaigns < ActiveRecord::Migration[7.0]
    def change
      create_table :campaigns do |t|
        t.string :name, null: false
        t.string :google_sheet_url, null: false
        t.boolean :check_naver_blog, default: false
        t.boolean :check_instagram, default: false
        t.boolean :check_threads, default: false
        t.text :selection_email_template
        t.text :rejection_email_template
        t.boolean :active, default: true
        
        t.timestamps
      end
      
      add_index :campaigns, :active
    end
  end
  
  # db/migrate/20240101000002_create_applicants.rb
  class CreateApplicants < ActiveRecord::Migration[7.0]
    def change
      create_table :applicants do |t|
        t.references :campaign, null: false, foreign_key: true
        t.string :name, null: false
        t.string :email, null: false
        t.string :phone
        t.string :naver_blog_url
        t.string :instagram_url
        t.string :threads_url
        t.boolean :verified, default: false
        t.boolean :selected, default: false
        t.json :verification_result
        t.datetime :verified_at
        t.datetime :email_sent_at
        
        t.timestamps
      end
      
      add_index :applicants, :email
      add_index :applicants, :verified
      add_index :applicants, :selected
    end
  end