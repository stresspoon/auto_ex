class ApplicantMailer < ApplicationMailer
  def selection_email
    @applicant = params[:applicant]
    @campaign = @applicant.campaign
    
    mail(
      to: @applicant.email,
      from: @campaign.sender_email,
      subject: @campaign.selected_email_subject
    )
  end

  def rejection_email
    @applicant = params[:applicant]
    @campaign = @applicant.campaign
    
    mail(
      to: @applicant.email,
      from: @campaign.sender_email,
      subject: @campaign.rejected_email_subject
    )
  end
end
