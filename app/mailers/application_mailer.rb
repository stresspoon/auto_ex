class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("DEFAULT_FROM_EMAIL", "noreply@experiencer-selector.com")
  layout "mailer"
end
