class SendResultEmailJob < ApplicationJob
  queue_as :default

  # Reuse EmailDispatcherJob to send result emails
  def perform(applicant_id = nil)
    Rails.logger.info '[SendResultEmailJob] Dispatching result emails'
    EmailDispatcherJob.new.perform(applicant_id)
  end
end
