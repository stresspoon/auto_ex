# Exception Notification Configuration
# This will send email notifications when exceptions occur in production

Rails.application.configure do
  # Only configure exception notification in production
  if Rails.env.production?
    config.middleware.use ExceptionNotification::Rack,
      # Email notifier configuration
      email: {
        email_prefix: "[#{ENV.fetch('APP_NAME', 'Experiencer Selector')} ERROR] ",
        sender_address: %{"Exception Notifier" <#{ENV.fetch('DEFAULT_FROM_EMAIL', 'noreply@experiencer-selector.com')}>},
        exception_recipients: [ENV.fetch('ERROR_EMAIL', 'admin@example.com')],
        delivery_method: :smtp,
        smtp_settings: {
          address: ENV.fetch('SMTP_HOST', 'smtp.gmail.com'),
          port: ENV.fetch('SMTP_PORT', 587).to_i,
          user_name: ENV.fetch('SMTP_USERNAME', ''),
          password: ENV.fetch('SMTP_PASSWORD', ''),
          authentication: :plain,
          enable_starttls_auto: true
        },
        # Email template customization
        sections: %w[request session environment backtrace],
        background_sections: %w[backtrace data],
        # Only send emails for these error types
        ignore_exceptions: %w[
          ActionController::RoutingError
          ActionController::InvalidAuthenticityToken
          ActionDispatch::Http::MimeNegotiation::InvalidType
          ActionController::BadRequest
          ActionController::UnknownFormat
          ActionController::NotImplemented
          AbstractController::ActionNotFound
          ActiveRecord::RecordNotFound
        ]
      }
  end
  
  # In development, you can still configure to see how it works
  if Rails.env.development?
    config.middleware.use ExceptionNotification::Rack,
      email: {
        email_prefix: "[#{ENV.fetch('APP_NAME', 'Experiencer Selector')} DEV ERROR] ",
        sender_address: %{"Exception Notifier" <#{ENV.fetch('DEFAULT_FROM_EMAIL', 'noreply@experiencer-selector.com')}>},
        exception_recipients: [ENV.fetch('ERROR_EMAIL', 'admin@example.com')],
        delivery_method: :test, # Use test delivery in development
        # Only send for server errors, not client errors
        ignore_exceptions: %w[
          ActionController::RoutingError
          ActionController::InvalidAuthenticityToken
          ActionDispatch::Http::MimeNegotiation::InvalidType
          ActionController::BadRequest
          ActionController::UnknownFormat
          ActionController::NotImplemented
          AbstractController::ActionNotFound
          ActiveRecord::RecordNotFound
        ]
      }
  end
end

# Custom error handling for background jobs
if defined?(Sidekiq)
  Sidekiq.configure_server do |config|
    config.error_handlers << Proc.new do |ex, ctx_hash|
      # Log the error
      Rails.logger.error "Sidekiq error: #{ex.class.name}: #{ex.message}"
      Rails.logger.error ex.backtrace.join("\n") if ex.backtrace
      
      # Send notification in production
      if Rails.env.production?
        ExceptionNotifier.notify_exception(ex, data: {
          sidekiq_context: ctx_hash,
          job_class: ctx_hash['job']&.[]('class'),
          job_args: ctx_hash['job']&.[]('args'),
          queue: ctx_hash['job']&.[]('queue'),
          error_class: ex.class.name,
          error_message: ex.message
        })
      end
    end
  end
end