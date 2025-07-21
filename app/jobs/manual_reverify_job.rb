class ManualReverifyJob < ApplicationJob
  queue_as :default

  # Re-run verification for all applicants
  def perform
    Rails.logger.info '[ManualReverifyJob] Starting full reverification'
    Applicant.find_each do |applicant|
      VerifyApplicantJob.new.perform(applicant.id)
    end
  end
end
