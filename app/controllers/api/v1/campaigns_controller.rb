class Api::V1::CampaignsController < ApplicationController
  def index
    today_applicants = Applicant.where(created_at: Date.current.all_day).count
    selection_rate = calculate_overall_selection_rate
    active_campaigns = Campaign.where(active: true).count
    
    render json: {
      today_applicants: today_applicants,
      selection_rate: selection_rate,
      active_campaigns: active_campaigns
    }
  end

  private

  def calculate_overall_selection_rate
    total_applicants = Applicant.count
    return 0 if total_applicants.zero?
    
    selected_applicants = Applicant.where(status: 'selected').count
    ((selected_applicants.to_f / total_applicants) * 100).round(1)
  end
end