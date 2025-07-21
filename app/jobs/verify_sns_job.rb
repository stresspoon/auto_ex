class VerifySnsJob < ApplicationJob
  queue_as :default

  # Simple wrapper around VerifyApplicantJob
  def perform(applicant_id)
    Rails.logger.info "[VerifySnsJob] Verifying applicant #{applicant_id}"
    VerifyApplicantJob.new.perform(applicant_id)
  end
end
